require "test_helper"

class ChatSearchTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @trip = chat(@user, "Trip ideas", user: "Where is it warm in May?", assistant: "Try <b>Lisbon</b>, it's 100% sunny.", tool: "secret-tool-output")
    @code = chat(@user, "Ruby help", user: "Sort an array")
    @other = chat(users(:two), "Lisbon for work", user: "Lisbon hotels")
    sign_in_as @user
  end

  test "finds chats by title and by message, with every word, ignoring case" do
    assert_equal [ @code ], @user.chats.search("ruby")
    assert_equal [ @trip ], @user.chats.search("LISBON")
    assert_equal [ @trip ], @user.chats.search("ideas lisbon may"), "words may be in the title and different messages"
    assert_empty @user.chats.search("lisbon array")
    assert_equal 2, @user.chats.search(" ").count
  end

  test "wildcards are plain text, and tool results aren't searched" do
    assert_equal [ @trip ], @user.chats.search("100%")
    assert_empty @user.chats.search("w_rm")
    assert_empty @user.chats.search("secret-tool-output")
  end

  test "results show the matching text, escaped, and link to that message" do
    get chats_path(q: "lisbon")

    reply = @trip.messages.find_by!(role: "assistant")
    assert_select "a[href=?]", chat_path(@trip, anchor: "message_#{reply.id}") do
      assert_select "mark", "Lisbon"
      assert_select "b", 0
    end
    assert_select "a[href^=?]", chat_path(@other), count: 0
    assert_select "input[type=search][value=lisbon]"

    get chats_path(q: "<nothing>")
    assert_select "p", text: /No chats match “<nothing>”/
  end

  private

  def chat(user, title, **messages)
    user.chats.create!(model: "test-model", provider: "openai", title:).tap do |chat|
      messages.each { |role, content| chat.messages.create!(role:, content:) }
    end
  end
end
