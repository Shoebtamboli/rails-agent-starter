require "test_helper"

class CurrentTimeTest < ActiveSupport::TestCase
  test "gives the date and time in the zone asked for, or UTC" do
    travel_to Time.utc(2026, 12, 18, 23, 30) do
      assert_equal({ timezone: "Asia/Tokyo", now: "2026-12-19T08:30:00+09:00", weekday: "Saturday" },
                   CurrentTime.new.execute(timezone: "Asia/Tokyo"))
      assert_equal "Etc/UTC", CurrentTime.new.execute[:timezone]
    end
  end

  test "an unknown zone is an error the model can fix" do
    assert_match(/Unknown time zone: Mars/, CurrentTime.new.execute(timezone: "Mars")[:error])
  end

  test "it's read-only, so Plan mode keeps it" do
    assert CurrentTime.read_only?
  end
end
