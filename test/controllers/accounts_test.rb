require "test_helper"

class AccountsTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    sign_in_as @user
  end

  test "settings opens on the account tab" do
    get settings_path
    assert_redirected_to account_path
  end

  test "changing email needs the current password" do
    patch account_path, params: { user: { email_address: "new@example.com", password_challenge: "wrong" } }
    assert_response :unprocessable_content
    assert_equal "one@example.com", @user.reload.email_address

    patch account_path, params: { user: { email_address: "new@example.com" } } # challenge left out
    assert_response :unprocessable_content

    patch account_path, params: { user: { email_address: "new@example.com", password_challenge: "password" } }
    assert_redirected_to account_path
    assert_equal "new@example.com", @user.reload.email_address
  end

  test "changing the password signs out other devices" do
    other_device = @user.sessions.create!

    patch account_path, params: { user: { password: "a brand new password", password_confirmation: "a brand new password", password_challenge: "password" } }

    assert_redirected_to account_path
    assert @user.reload.authenticate("a brand new password")
    assert_not Session.exists?(other_device.id)
  end

  test "deleting the account needs the password and removes everything" do
    chat = @user.chats.create!(model: "test-model", provider: "openai")
    RubyLLM::ActiveRecord::Usage.create!(owner: @user, chat:, operation: "chat", provider: "openai", model: "test-model", status: "succeeded")

    delete account_path, params: { password_challenge: "wrong" }
    assert User.exists?(@user.id)

    delete account_path, params: { password_challenge: "password" }
    assert_redirected_to new_session_path
    assert_not User.exists?(@user.id)
    assert_not Chat.exists?(chat.id)
    assert_equal 0, RubyLLM::ActiveRecord::Usage.where(owner_id: @user.id).count
  end
end
