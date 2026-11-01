class CurrentTime < ApplicationTool
  description "Returns the current date and time. Use for any question about today, now, or time zones."
  parameter :timezone, description: "IANA time zone such as Europe/Berlin. Defaults to UTC.", required: false
  read_only

  def execute(timezone: "UTC")
    zone = ActiveSupport::TimeZone[timezone]
    return { error: "Unknown time zone: #{timezone}" } unless zone

    { timezone: zone.tzinfo.identifier, now: zone.now.iso8601 }
  end
end
