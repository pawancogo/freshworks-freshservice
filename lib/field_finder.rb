require 'pagy'
class FieldFinder

  PAGE_LIMIT = 20
  ESCAPE_CHARACTER = '‣'

  include Pagy::Backend
  include ActiveRecord::Sanitization::ClassMethods

  attr_accessor :parent_id, :level, :next_page 

 	def initialize(params = {})
	  @field_type = params[:field_type]
		@parent_id = params[:parent_id] 
    @parent_name = params[:parent_name] 
		@field_id = params[:field_id] 
    @parent_field_id = params[:parent_field_id] 
		@search_params = sanitize_sql_like(CGI.escapeHTML(params[:search_params]),ESCAPE_CHARACTER)
		@module_type = params[:module_type]
		page = params[:page].to_i
		@page = ((page > 0 || page == -1) ? page : 1 )
    @level = params[:level]
    @ignore_default = params[:ignore_default]
  end

  def find(result)
    data = {results: result}
    data[:more] = @next_page
    data
  end

  private 

    attr_reader   :field_type, :parent_name, :field_id, :parent_field_id,
                  :search_params, :module_type, :page, :ignore_default
 

  	def default_value_required?
  		(page.abs == 1 && search_params.blank? && !ignore_default) ? [{ id: '', name: ''}] : []
  	end

  	def query_condition
      search_params.blank? ? "" : ["value like ? ESCAPE '#{ESCAPE_CHARACTER}'","%#{@search_params}%"]
  	end

  	def paginate_items(items)
      return items if @page == -1
      pagy, paginated_items = pagy_countless(items, items: PAGE_LIMIT, page: @page)
    	@next_page = !!pagy.next 
    	paginated_items
    end

end
