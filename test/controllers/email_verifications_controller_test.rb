require "test_helper"

class EmailVerificationsControllerTest < ActionDispatch::IntegrationTest
  setup { Rails.configuration.x.verify_emails = true }
  teardown { Rails.configuration.x.verify_emails = false }

  test "signing up sends a link, and signs in only once it's confirmed" do
    sign_up
    user = User.find_by!(email_address: "new@example.com")
    assert_enqueued_email_with EmailVerificationsMailer, :verify, args: [ user ]
    assert_redirected_to new_session_path
    assert_empty user.sessions

    assert_enqueued_emails(1) { sign_in } # a new link
    assert_empty user.sessions
    assert_enqueued_emails(0) { sign_in "wrong password" }

    token = user.generate_token_for(:email_verification)
    get email_verification_path(token)
    assert_select "form button", "Confirm email"
    assert_not user.reload.email_verified # opening the link isn't enough

    patch email_verification_path(token)
    assert_redirected_to new_session_path
    assert_empty user.sessions

    sign_in
    assert_redirected_to root_path
    assert_equal 1, user.sessions.count
  end

  test "bad, expired and outdated links are refused" do
    user = users(:one)
    user.update!(email_verified: false)
    expired = user.generate_token_for(:email_verification)
    travel 25.hours
    outdated = user.generate_token_for(:email_verification)
    user.update!(email_address: "other@example.com")

    [ "nonsense", expired, outdated ].each do |token|
      patch email_verification_path(token)
      assert_equal "That link is invalid or has expired. Sign in to get a new one.", flash[:alert]
    end
    assert_not user.reload.email_verified
  end

  test "resetting the password confirms the email too" do
    user = users(:one)
    user.update!(email_verified: false)

    put password_path(user.password_reset_token), params: { password: "a new long password", password_confirmation: "a new long password" }
    assert user.reload.email_verified
  end

  test "the email links to the confirmation page" do
    mail = EmailVerificationsMailer.verify(users(:one))
    assert_equal [ "one@example.com" ], mail.to
    [ mail.html_part, mail.text_part ].each { |part| assert_match %r{http://example.com/email_verifications/\S+}, part.body.to_s }
  end

  private

  def sign_up
    post registration_path, params: { user: { email_address: "new@example.com", password: "long enough pw", password_confirmation: "long enough pw" } }
  end

  def sign_in(password = "long enough pw")
    post session_path, params: { email_address: "new@example.com", password: password }
  end
end
