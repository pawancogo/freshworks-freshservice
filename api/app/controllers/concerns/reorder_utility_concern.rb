# frozen_string_literal: true
module ReorderUtilityConcern extend ActiveSupport::Concern
  included do
    before_action :validate_reorder_params, only: :reorder 
  end

  def reorder
    new_pos = params[:reorderlist]
    items_modified = []
    reorder_scoper.each do |reorder_item|
        id = get_id(reorder_item)
        new_p = new_pos[id]
        if new_p.present? && reorder_item.position != new_p
            items_modified << reorder_item
            reorder_item.update_columns(position: new_p.to_i)
        end
    end
    clear_reorder_cache(items_modified)
    head 204
  end

  def compare_and_reorder # Used for survey trigger audit logs reorder.
    new_pos = params[:reorderlist]
    old_pos = params[:initial_items_position]
    reorder_scoper.each do |reorder_item|
      new_p = new_pos[reorder_item.id.to_s]
      old_p = old_pos[reorder_item.id.to_s]
      if reorder_item.position != new_p
        reorder_item.position = new_p
        if old_p != new_p
          reorder_item.frontend_positions = [old_p, new_p]
          reorder_item.save
        else
          reorder_item.update_columns(position: new_p) if new_p.present?
        end
      end
    end
    head :no_content
  end

  private

  def clear_reorder_cache(items)
    # no-op. override in classes which require a cache clear
  end

  def validate_reorder_params
    params[cname].permit(permit_fields)
    reorderlist = ReorderUtilityValidation.new(params[cname])
    render_custom_errors(reorderlist, true) unless reorderlist.valid?
  end

  def get_id(item)
    item.id.to_s
  end

  def permit_fields
    [reorderlist: {}, initial_items_position: {}]
  end
end