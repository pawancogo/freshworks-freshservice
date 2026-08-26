require_relative '../../spec_helper'

module Ticket
  RSpec.describe InlineImagesController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    before { setup }
    it("create ticket inline image success") do
      file = fixture_file_upload("/image33kb.jpg", "image/jpeg")
      post(:create, construct_params(:file => file))
      assert_response(201)
      attachment = Account.current.attachments.last
      expect("Tickets Image Upload").to(eq(attachment.attachable_type))
      match_json(:link => attachment.inline_url, :fileid => attachment.id)
    end
    it("create ticket inline image failure") do
      file = fixture_file_upload("/image33kb.jpg", "jpg")
      post(:create, construct_params(:file => file))
      match_json(:error => "Error : Uploaded file is not a valid extension. Only JPG, JPEG, GIF, PNG, BMP and TIFF files are allowed.", :uniquekey => nil)
    end
  end
end
