# frozen_string_literal: true
module PagySupportMethods
  require 'pagy'
  require 'pagy/extras/countless'
  require 'pagy/extras/array'
  require 'pagy/extras/overflow' # added to handle overflow page issue

  include Pagy::Backend

  def self.included(base)
    base.send :before_action, :validate_pagination_params, only: :index
  end

  # rubocop:disable Metrics/AbcSize
  def validate_pagination_params
    params[:page] = params[:page].to_i
    params[:page] = 1 if params[:page] <= 0

    params[:per_page] = params[:per_page].to_i
    params[:per_page] = pagination_options[:per_page] unless params[:per_page] > 0 && params[:per_page] <= pagination_options[:max_per_page]

    params[:order] = params[:order].eql?('desc') ? :desc : :asc
  end
  # rubocop:enable Metrics/AbcSize

  def paginate_items(items)
    # in order to avoid unnecessary count query pagy_countless is used.
    pagy, paginated_items = items.is_a?(Array) ? pagy_array(items, items: per_page, page: page) :
      pagy_countless(items, items: per_page, page: page)
    add_link_header(page: (page + 1)) if pagy.next
    paginated_items
  end

  private

  # Add link header if next page exists.
  def add_link_header(query_parameters)
    response.headers['Link'] = construct_link_header(query_parameters)
  end

  def add_total_entries(total_items)
    response.headers['X-Search-Results-Count'] = total_items.to_s
  end
  # Construct link header for paginated collection
  def construct_link_header(updated_query_parameters)
    query_string = '?'

    # Construct query string with updated_query_parameters.
    request.query_parameters.merge(updated_query_parameters).each { |x, y| query_string = "#{query_string}#{x}=#{y}&" }
    "<#{engine_url_for}#{query_string.chop}>; rel=\"next\""
  end

  def engine_url_for
    url_for(only_path: false)
  end

  def page
    params[:page] || pagination_options[:page]
  end

  def per_page
    params[:per_page] || pagination_options[:per_page]
  end

  def pagination_options
    ApiConstants::DEFAULT_PAGINATE_OPTIONS
  end
end
