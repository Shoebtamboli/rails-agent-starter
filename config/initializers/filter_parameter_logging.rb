# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
# Exact "content" and "title" keep what people write to the models out of the logs (and #inspect),
# without hiding keys like content_type.
Rails.application.config.filter_parameters += [
  :passw, :email, :secret, :token, :_key, :crypt, :salt, :certificate, :otp, :ssn, :cvv, :cvc, /\Acontent\z/, /\Atitle\z/, /\Ainput\z/, /\Aprompt\z/, /\Aq\z/
]
