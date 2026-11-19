# Be sure to restart your server when you modify this file.
# See https://guides.rubyonrails.org/security.html#content-security-policy-header

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.script_src  :self
    # Inline style="" attributes anchor the popover menus.
    policy.style_src   :self, :unsafe_inline
    # Add your bucket's host if Active Storage serves files from cloud storage.
    policy.img_src     :self, :data, :blob
    policy.font_src    :self, :data
    policy.object_src  :none
    policy.base_uri    :self
    # No form_action: signing in to a connector redirects a form post to its OAuth server.
  end

  # Lets the importmap's inline scripts run, and Turbo's (it reads the nonce from csp_meta_tag).
  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
end
