class HelpdeskReports::Workers::ReportsQueryExecution
   extend Resque::AroundPerform

   @queue = "itil_reports_query_queue"

   QUERY_TEMPLATE = {
          "Catalog Item Category Update".freeze => "UPDATE %{table_name} SET category_id = %{category}
                                                    WHERE account_id = %{account} AND item_id = %{item}",

          } 

    class << self

      include Itil::CustomReports::ReportsHelper

      def perform(params)
        begin 
          params[:variables].symbolize_keys!
          params[:variables][:table_name] = '%s' #Redshift table name assigned on reports server side
          params[:query] = get_query(params)
          params.delete(:variables)
          execute_query_on_reports_server(params)
        rescue => e
          HelpdeskReports::Logger.log("Reports Query Construction Failed with exception #{e.message} due to #{e.backtrace}") 
        end 
      end


    private

      def get_query(args)
        QUERY_TEMPLATE[args[:activity]] % args[:variables]
      end

    end 

end