# Connector tokens are encrypted. Keys come from credentials when present
# (bin/rails db:encryption:init); otherwise they are derived from
# secret_key_base, so a fresh clone works without extra setup.
unless Rails.application.credentials.active_record_encryption.present?
  generator = Rails.application.key_generator

  ActiveRecord::Encryption.configure(
    primary_key: generator.generate_key("active_record_encryption.primary_key").unpack1("H*"),
    deterministic_key: generator.generate_key("active_record_encryption.deterministic_key").unpack1("H*"),
    key_derivation_salt: generator.generate_key("active_record_encryption.key_derivation_salt").unpack1("H*")
  )
end
