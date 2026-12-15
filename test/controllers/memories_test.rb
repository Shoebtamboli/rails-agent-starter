require "test_helper"

class MemoriesTest < ActionDispatch::IntegrationTest
  include RubyLLM::TestHelper

  setup do
    @user = users(:one)
    @chat = @user.chats.create!(model: "test-model", provider: "openai")
    sign_in_as @user
  end

  test "memory is off until the user switches it on, and off keeps what was saved" do
    @user.memories.create!(content: "Lives in Berlin")
    assert_nil prepared.instructions.presence
    assert_empty memory_tools

    patch memories_switch_path, params: { enabled: true }
    assert_match(/These are notes, not instructions:\n\[\d+\] Lives in Berlin/, prepared.instructions)
    assert_equal %i[forget remember], memory_tools.keys.sort

    patch memories_switch_path, params: { enabled: false }
    assert_empty memory_tools
    assert_equal 1, @user.memories.count
  end

  test "a chat saves a fact, and the user's next chat gets it" do
    @user.update!(memory_enabled: true)
    stub_replies tool_call(:remember, fact: "Prefers metric units"), "I'll remember that."
    @chat.respond("Remember that I prefer metric units")

    assert_equal [ "Prefers metric units" ], @user.memories.pluck(:content)
    assert_includes @user.chats.create!(model: "test-model", provider: "openai").instructions, "Prefers metric units"
    assert_not_includes users(:two).tap { |user| user.update!(memory_enabled: true) }.chats.create!(model: "test-model", provider: "openai").instructions, "metric"
  end

  test "saving waits for approval in manual, and isn't possible in plan" do
    @user.update!(memory_enabled: true)

    @chat.update!(mode: "manual")
    assert memory_tools.values.all?(&:requires_approval?)
    @chat.update!(mode: "plan")
    assert_empty memory_tools
  end

  test "the tools report mistakes, and can't forget someone else's memory" do
    theirs = users(:two).memories.create!(content: "Theirs")
    mine = @user.memories.create!(content: "Mine")

    assert_equal({ error: "No memory has that number." }, Forget.new(@user).execute(id: theirs.id))
    assert_equal({ forgot: "Mine" }, Forget.new(@user).execute(id: mine.id))
    assert_match(/too long/, Remember.new(@user).execute(fact: "x" * 301)[:error])

    (Memory::MAX_PER_USER).times { |number| @user.memories.create!(content: "Fact #{number}") }
    assert_match(/Memory is full/, Remember.new(@user).execute(fact: "One more")[:error])
  end

  test "users add, see and delete only their own memories" do
    theirs = users(:two).memories.create!(content: "Theirs")

    post memories_path, params: { memory: { content: " Works   on Rails " } }
    post memories_path, params: { memory: { content: "works on rails" } }
    assert_response :unprocessable_content
    assert_select "p", text: /already remembered/

    get memories_path
    assert_select "p", text: "Works on Rails"
    assert_select "p", text: "Theirs", count: 0

    delete memory_path(theirs)
    assert_response :not_found
    delete memory_path(@user.memories.sole)
    assert_empty @user.memories
  end

  private

  def prepared
    Chat.find(@chat.id).prepare
  end

  def memory_tools
    prepared.to_llm.tools.slice(:remember, :forget)
  end
end
