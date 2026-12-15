require "test_helper"

class SkillTest < ActiveSupport::TestCase
  test "loads frontmatter, instructions and tools from SKILL.md" do
    skill = Skill.where("timekeeper").first

    assert_equal "Timekeeper", skill.name
    assert_equal [ CurrentTime ], skill.tools
    assert_includes skill.instructions, "current_time"
  end

  test "the example skill in app/skills loads with its tool" do
    skill = Skill.load(Rails.root.join("app/skills/dates/SKILL.md"))

    assert_equal [ "dates", "Dates and times" ], [ skill.slug, skill.name ]
    assert_equal [ CurrentTime ], skill.tools
  end

  test "rejects a SKILL.md without frontmatter" do
    Tempfile.create([ "SKILL", ".md" ]) do |file|
      file.write("just text")
      file.flush
      assert_raises(ArgumentError) { Skill.load(file.path) }
    end
  end
end
