# frozen_string_literal: true
module UserDocumentsHelper
  PER_PAGE = 10

  private

  def get_user_documents(user)
    user_documents = user.catalog_requested_documents.active.published.with_ticket_documents_context.includes(note: :attachments).order(id: :desc)
    catalog_requested_documents = user_documents.select do |requested_document|
      current_user.id == user.id || requested_document.viewable?(current_user)
    end
    catalog_requested_documents = catalog_requested_documents.paginate(page: params[:page] || 1, per_page: PER_PAGE)
    options = {
      view: :requested_documents,
      root: :requested_documents,
      meta: meta_data(catalog_requested_documents)
    }
    RequestedDocumentBlueprint.render(catalog_requested_documents.flatten, options)
  end

  def meta_data(items)
    {
      current_page: items.current_page,
      per_page: items.per_page,
      total_pages: items.total_pages,
      total_entries: items.total_entries
    }
  end
end
