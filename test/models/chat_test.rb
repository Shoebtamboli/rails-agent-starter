require "test_helper"

class ChatTest < ActiveSupport::TestCase
  setup do
    @chat = users(:one).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true)
  end

  test "auto mode registers skill tools as they are" do
    @chat.update!(skill_names: [ "timekeeper" ])

    tool = registered_tools.fetch(:current_time)
    assert_not tool.requires_approval?
  end

  test "manual mode gates every tool behind approval under the same name" do
    @chat.update!(skill_names: [ "timekeeper" ], mode: "manual")

    tool = registered_tools.fetch(:current_time)
    assert tool.requires_approval?
    assert_not CurrentTime.requires_approval?, "the shared tool class must stay untouched"
  end

  test "plan mode keeps only read-only tools and adds plan instructions" do
    write_tool = Class.new(ApplicationTool) { def self.name = "WriteThing" }
    mixed_skill = Data.define(:instructions, :tools).new("Mixed skill", [ CurrentTime, write_tool ])

    with_skills([ mixed_skill ]) do
      @chat.update!(mode: "plan")
      assert_equal [ :current_time ], registered_tools.keys
    end

    system_prompt = @chat.to_llm.messages.select { |message| message.role == :system }.map(&:content).join
    assert_includes system_prompt, "plan mode"
  end

  test "apply_settings ignores unknown skills, connectors and modes" do
    @chat.apply_settings(mode: "yolo", skill_names: [ "concise", "missing" ], connector_ids: [ "999" ])

    assert_equal "auto", @chat.mode
    assert_equal [ "concise" ], @chat.skill_names
    assert_empty @chat.connector_ids
  end

  test "a fresh chat is not waiting on tools" do
    assert_not @chat.paused_on_tools?
    assert_not @chat.plan_ready?
  end

  test "a model that can't call tools gets none, and the chat says so" do
    chat = users(:one).chats.create!(model: "small-test", provider: "openai")
    chat.update!(skill_names: [ "timekeeper" ])

    assert_empty chat.prepare.to_llm.tools
    assert chat.tools_unsupported?
    assert_not @chat.tools_unsupported?, "test-model supports tools"
  end

  test "clean_title turns a model reply into a short title" do
    assert_equal "Lisbon Food and History Trip", Chat.clean_title("Title: \"Lisbon Food and History Trip\"\nHope that helps!")
    assert_equal "Azure Blob Tiers", Chat.clean_title("**Azure Blob Tiers**")
    assert_nil Chat.clean_title("   ")
    assert_operator Chat.clean_title("word " * 40).length, :<=, 60
  end

  private

  def registered_tools
    @chat.prepare.to_llm.tools
  end

  def with_skills(skills)
    original = Skill.method(:where)
    Skill.define_singleton_method(:where) { |_slugs| skills }
    yield
  ensure
    Skill.define_singleton_method(:where, original)
  end
end
