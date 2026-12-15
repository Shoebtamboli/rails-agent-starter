require "test_helper"

class AttachmentsTest < ActiveSupport::TestCase
  test "files over the size limit, or of a type not listed, are dropped" do
    pdf = upload("report.pdf", "application/pdf", "x" * 2_000)
    png = upload("chart.png", "image/png", "x" * 10)

    with_attachments(max_size_mb: 0.001, types: []) do # about 1 KB
      assert_not ComposerParams.allowed_attachment?(pdf)
      assert ComposerParams.allowed_attachment?(png)
    end

    with_attachments(max_size_mb: 25, types: [ "image/*" ]) do
      assert_not ComposerParams.allowed_attachment?(pdf)
      assert ComposerParams.allowed_attachment?(png)
    end

    assert_not ComposerParams.allowed_attachment?("/etc/passwd"), "never a String"
  end

  private

  def upload(name, type, body)
    file = Tempfile.new(name).tap { |tmp| tmp.write(body) && tmp.rewind }
    ActionDispatch::Http::UploadedFile.new(tempfile: file, filename: name, type:)
  end

  def with_attachments(**settings)
    previous = Rails.configuration.x.llm[:attachments]
    Rails.configuration.x.llm[:attachments] = settings
    yield
  ensure
    Rails.configuration.x.llm[:attachments] = previous
  end
end
