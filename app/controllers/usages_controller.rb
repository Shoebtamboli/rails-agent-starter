class UsagesController < ApplicationController
  layout "settings"

  PERIODS = { "30d" => "Last 30 days", "all" => "All time" }.freeze

  def show
    @period = PERIODS.key?(params[:period]) ? params[:period] : "30d"

    usage = Current.user.ruby_llm_usages
    usage = usage.where(created_at: 30.days.ago..) if @period == "30d"

    @report = UsageReport.new(usage)
    @chats = Current.user.chats.with_opener_content.where(id: @report.by_chat.pluck(:chat_id)).index_by(&:id)
  end
end
