# frozen_string_literal: true
class Attachments::SharedAttachmentsController < AttachmentsController

  def destroy
    if @item.shared_attachments.destroy_all
      super
    else
      render_custom_errors
    end
  end

  private

    def check_draft_type
      render_errors({message: I18n.t('multifile_attachments.invalid_attachment_type')}) unless @item.attachable_type == "Account"
    end

    def build_object
      @item = scoper.build(attachment_params)
      @item.attachable = current_account
      @item.shared_attachments.standalone.build(attachment: @item)
    end

end
