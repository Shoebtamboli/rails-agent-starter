# An example tool. Models don't know today's date, so this one tells them; the "dates" skill
# (app/skills/dates) and ActionItemsAgent (app/agents) use it.
#
# A tool is a RubyLLM tool: a description the model reads, parameters, and #execute. Treat
# arguments as untrusted input, and return { error: ... } for mistakes the model can fix.
class CurrentTime < ApplicationTool
  description "Returns the current date and time. Use for any question about today, now, or time zones."
  parameter :timezone, description: "IANA time zone such as Europe/Berlin. Defaults to UTC.", required: false
  read_only # it changes nothing, so it stays available in Plan mode

  def execute(timezone: "UTC")
    zone = ActiveSupport::TimeZone[timezone.to_s]
    return { error: "Unknown time zone: #{timezone}. Use an IANA name such as Europe/Berlin." } unless zone

    now = zone.now
    { timezone: zone.tzinfo.identifier, now: now.iso8601, weekday: now.strftime("%A") }
  end
end
