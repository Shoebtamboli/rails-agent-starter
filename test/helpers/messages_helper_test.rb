require "test_helper"

class MessagesHelperTest < ActionView::TestCase
  test "renders markdown and strips raw html from model output" do
    html = markdown("**bold**\n\n- item\n\n<script>alert(1)</script>")

    assert_includes html, "<strong>bold</strong>"
    assert_includes html, "<li>item</li>"
    assert_not_includes html, "<script>"
  end
end
