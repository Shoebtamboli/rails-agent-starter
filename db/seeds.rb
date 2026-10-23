# A development account, so you can sign in right after bin/setup.
if Rails.env.development?
  User.find_or_create_by!(email_address: "dev@example.com") do |user|
    user.password = "dev-password-123"
  end
end
