# frozen_string_literal: true

module Channel
  module Internal
    class DepartmentsController < ::DepartmentsController
      include Channel::Internal::InternalServicesConcern

      def index
        load_objects
        render_options = { view: :public_api, root: :departments }
        render_options[:meta] = ListMetaBuilder.new(@items) if params[:ids].blank? && params[:names].blank?
        @json_response = Itil::DepartmentBlueprint.render(@items, render_options)
        render '/json_response'
      end

      def show
        @json_response = Itil::DepartmentBlueprint.render(@item, view: :public_api, root: :department)
        render '/json_response'
      end

      private

      def validate_filter_params
        return if params[:ids].blank? && params[:names].blank?
      end

      def load_objects
        if params[:names].present?
          @items = scoper.where(name: params[:names].split(',').map(&:strip))
        elsif params[:ids].present?
          @items = scoper.where(id: params[:ids].split(','))
        else
          @items = scoper.paginate(page: page, per_page: per_page)
        end
      end
    end
  end
end
