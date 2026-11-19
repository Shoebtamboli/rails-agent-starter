require "test_helper"

class AuthenticationTest < ActionDispatch::IntegrationTest
  test "signed-out visitors are sent to sign in" do
    get root_path
    assert_redirected_to new_session_path
  end

  test "signing up creates the account with the starter connectors and signs in" do
    assert_difference "User.count" do
      post registration_path, params: { user: { email_address: "New@Example.com", password: "long enough pw", password_confirmation: "long enough pw" } }
    end
    assert_redirected_to root_path
    assert_equal Rails.application.config_for(:starter)[:connectors].pluck(:name),
                 User.find_by!(email_address: "new@example.com").connectors.order(:id).pluck(:name)

    follow_redirect!
    assert_response :success
    assert_includes response.body, "new@example.com"
  end

  test "sign-up rejects short passwords" do
    assert_no_difference "User.count" do
      post registration_path, params: { user: { email_address: "a@example.com", password: "short", password_confirmation: "short" } }
    end
    assert_response :unprocessable_content
  end

  test "sign-up is closed when ALLOW_SIGNUPS is off" do
    Rails.configuration.x.allow_signups = false

    get new_registration_path
    assert_redirected_to new_session_path
    assert_no_difference("User.count") { post registration_path, params: { user: { email_address: "x@example.com", password: "long enough pw" } } }
  ensure
    Rails.configuration.x.allow_signups = true
  end
end

class OwnershipTest < ActionDispatch::IntegrationTest
  setup do
    @chat = users(:one).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true)
    @connector = users(:one).connectors.create!(name: "Docs", url: "https://example.com/mcp")
    sign_in_as users(:two)
  end

  test "another user's chats are not found" do
    get chat_path(@chat)
    assert_response :not_found

    post chat_messages_path(@chat), params: { content: "hi" }
    assert_response :not_found

    patch chat_approval_path(@chat, 1), params: { decision: "approve" }
    assert_response :not_found
  end

  test "another user's connectors are not found or listed" do
    get edit_connector_path(@connector)
    assert_response :not_found

    post connector_sign_in_path(@connector)
    assert_response :not_found

    get connectors_path
    assert_not_includes response.body, "Docs"
  end

  test "a chat can't switch on another user's connector" do
    own_chat = users(:two).chats.create!(model: "test-model", provider: "openai", assume_model_exists: true)
    own_chat.apply_settings(connector_ids: [ @connector.id.to_s ])

    assert_empty own_chat.connector_ids
  end
end
