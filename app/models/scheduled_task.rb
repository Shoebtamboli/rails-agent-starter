# A prompt that runs on a schedule. Each run is a new chat, with this task's model, mode, skills
# and connectors. ScheduledTask.run_due is called every minute: by Solid Queue in production
# (config/recurring.yml), and by a timer in the web server in development (config/application.rb).
class ScheduledTask < ApplicationRecord
  FREQUENCIES = { "hourly" => "Every hour", "daily" => "Every day", "weekdays" => "Every weekday", "weekly" => "Every week" }.freeze
  MAX_PER_USER = 20

  belongs_to :user
  belongs_to :last_chat, class_name: "Chat", optional: true

  enum :frequency, FREQUENCIES.keys.index_by(&:itself), validate: true
  normalizes :skill_names, :connector_ids, with: ->(values) { Array(values).map(&:to_s).compact_blank }

  validates :title, presence: true, length: { maximum: 50 }
  validates :prompt, presence: true, length: { maximum: 10_000 }
  validates :run_time, format: { with: /\A([01]\d|2[0-3]):[0-5]\d\z/, message: "must be a time such as 09:00" }
  validates :weekday, inclusion: { in: 0..6 }
  validates :mode, inclusion: { in: Chat::MODES.keys }
  validates :model, format: { with: /\A[^:]+:.+\z/, message: "must be picked" }
  validate :time_zone_exists
  validate :within_limit, on: :create

  scope :due, -> { where(enabled: true, next_run_at: ..Time.current) }

  before_save :schedule_next_run, if: -> { new_record? || (changed & %w[frequency run_time weekday time_zone enabled]).any? }

  def self.run_due
    due.find_each(&:run_if_due)
  end

  # Moves next_run_at on before running, so two schedulers can't run the same occurrence twice.
  # Runs missed while the app was down happen once, not once per missed time.
  def run_if_due
    claimed = self.class.where(id:, enabled: true, next_run_at:).update_all(next_run_at: next_occurrence)
    run if claimed == 1
  end

  # Starts a chat with the prompt and returns it, or nil with last_error set when it can't start.
  def run
    chat = user.chats.new(title: "#{title} · #{Time.current.in_time_zone(time_zone).strftime("%b %-d")}")
    chat.apply_settings(model:, mode:, skill_names:, connector_ids:)
    chat.respond_later(prompt)
    update_columns(last_run_at: Time.current, last_chat_id: chat.id, last_error: nil)
    chat
  rescue StandardError => error # one broken task must not stop the others
    Rails.error.report(error)
    update_columns(last_run_at: Time.current, last_chat_id: nil, last_error: error.message.lines.first.to_s.strip.truncate(250))
    nil
  end

  # The first time after +from+ this task should run, in its own time zone (so 09:00 stays 09:00
  # when the clocks change).
  def next_occurrence(from: Time.current)
    now = from.in_time_zone(time_zone)
    return now.beginning_of_hour + 1.hour if hourly?

    hour, minute = run_time.split(":").map(&:to_i)
    (0..7).each do |days|
      date = now.to_date + days
      time = now.time_zone.local(date.year, date.month, date.day, hour, minute)
      return time if time > now && runs_on?(date)
    end
  end

  def schedule_text
    case frequency
    when "hourly" then "Every hour"
    when "weekly" then "Every #{Date::DAYNAMES[weekday]} at #{run_time}"
    else "#{FREQUENCIES[frequency]} at #{run_time}"
    end
  end

  # What came of the last run, for the tasks page.
  def last_run_status
    if last_error then "Couldn't start: #{last_error}"
    elsif last_chat.nil? then nil
    elsif last_chat.open_approvals.any? then "Waiting for your approval"
    elsif last_chat.messages.where(role: "assistant").where.not(content: [ nil, "" ]).exists? then "Answered"
    elsif last_run_at > 10.minutes.ago then "Running"
    else "No answer. The model may have been unavailable."
    end
  end

  private

  def runs_on?(date)
    case frequency
    when "weekdays" then date.on_weekday?
    when "weekly" then date.wday == weekday
    else true
    end
  end

  def schedule_next_run
    self.next_run_at = enabled? ? next_occurrence : nil
  end

  def time_zone_exists
    errors.add(:time_zone, "isn't known") unless ActiveSupport::TimeZone[time_zone.to_s]
  end

  def within_limit
    errors.add(:base, "You can have up to #{MAX_PER_USER} tasks. Delete one first.") if user && user.scheduled_tasks.count >= MAX_PER_USER
  end
end
