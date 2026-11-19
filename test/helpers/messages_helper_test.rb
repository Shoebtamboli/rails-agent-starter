require "test_helper"

class MessagesHelperTest < ActionView::TestCase
  test "renders markdown and strips raw html from model output" do
    html = markdown("**bold**\n\n- item\n\n<script>alert(1)</script>")

    assert_includes html, "<strong>bold</strong>"
    assert_includes html, "<li>item</li>"
    assert_not_includes html, "<script>"
  end

  test "links only to safe schemes, so a reply can't carry a javascript: link" do
    html = markdown("[a](javascript:alert(1)) [b](JaVaScRiPt:alert(1)) [c](data:text/html,x) [ok](https://example.com)")

    assert_equal [ "https://example.com" ], Nokogiri::HTML5.fragment(html).css("a").map { |link| link["href"] }
  end
end
