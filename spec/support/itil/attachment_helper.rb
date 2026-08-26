module Itil::AttachmentHelper
	
	def create_txt_file file_full_path, content = "test"
        File.open(file_full_path, "w") do |f|
          f.write(content)
        end
    end

  def build_itil_attachment(attachable_type)
    attachment = @account.itil_attachments.build(
        content: ActionDispatch::Http::UploadedFile.new({
          filename: +'image.gif',
          tempfile: File.new('./spec/fixtures/files/image.gif')
        }),
        attachable_type: attachable_type
      )
    attachment.save
    attachment
  end
end
