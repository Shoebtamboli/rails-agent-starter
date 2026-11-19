# A development account, so you can sign in right after bin/setup.
if Rails.env.development? && !User.exists?(email_address: "dev@example.com")
  User.create!(email_address: "dev@example.com", password: "dev-password-123").add_starter_connectors
end
