# Everything under /admin. To anyone else these pages don't exist. Admins see accounts, spending and
# failed jobs, never what people write in their chats.
class Admin::BaseController < ApplicationController
  layout "admin"

  before_action -> { raise ActiveRecord::RecordNotFound unless Current.user.admin? }
end
