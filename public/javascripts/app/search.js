!function($){

	"use strict"

	if(window['SearchResults']){ 
		return true; 
	}

	window.App.Search = {
		onFirstVisit: function() {},
		onVisit: function() {},
		onLeave: function() {
			try{
				window['search_page'].destroy();
			}
			catch(e){}
		},
	}

	window.SearchResults = ProtoClass.create();

	SearchResults.prototype = {
		initialize: function(){
			this.searchedTicketIds = []
			this.container = jQuery('#search-page-results')
			this.bindEvents()
			jQuery("body").addClass("search_v2");
		},
		namespace: function(){
			return '.search_results';
		},
		searchResultsData: function(){
			return window.SEARCH_RESULTS_PAGE.data;
		},
		bindEvents: function(){
			var $this = this;
			jQuery('body').on('submit'+$this.namespace(), '.search-form', function(ev){ $this.pjaxifyUrl(ev) });
			jQuery('body').on('click'+$this.namespace(), '.search-sorting-wrapper .nav-tabs li', function(){ 
				$this.setActiveTab() 
			});
		},
		pjaxifyUrl: function(ev){
			ev.preventDefault();
			var searchKey = encodeURIComponent(jQuery('.search-input').val());
			var url = jQuery('.search-form').attr('action')+'?term='+searchKey;
			pjaxify(url);
		},
		setActiveTab: function(){
			jQuery('.search-sorting-wrapper .nav-tabs li').removeClass('active');
		},
		processAndRenderResults: function(){
			var resultHtml = "<ul>"
			var data = this.searchResultsData()
			var $this = this
			if(data.results.length){
				jQuery(".searchlist-total-count").html("<span>Showing <b>"+ (data.offset + 1) +"</b> - <b>"+ (data.offset + data.results.length) +"</b> of "+data.total_entries+"</span>").show();
				jQuery("#ticket_pagination").html(data.pagination_str);
			}
			for(var i=0;i<data.results.length;i++)
			{
				var result = data.results[i];
				if(jQuery.type(data.results[i].module_type) != "undefined"){
					if(i != 0){
						resultHtml += "</ul><ul>"
					}
					switch(data.results[i].module_type){
						case "journey_requests":
							resultHtml += "<li class='heading'><span class='journey-request-logo'></span>"+data.results[i].heading+"</li>";
							break;
						case "departments":
							resultHtml += "<li class='heading'><span class='ficon-company_building_new'></span>"+data.results[i].heading+"</li>";
							break;
						case "agents":
							resultHtml += "<li class='heading'><span class='ficon-agent_new'></span>"+data.results[i].heading+"</li>";
							break;
						case "contacts":
							resultHtml += "<li class='heading'><span class='ficon-requester_new'></span>"+data.results[i].heading+"</li>";
							break;
						case "purchase_orders":
							resultHtml += "<li class='heading'><span class='ficon-purchase_orders'></span>"+data.results[i].heading+"</li>";
							break;
						case "project_issues":
							resultHtml += "<li class='heading'><span class='ficon-task_dashboard'></span>"+data.results[i].heading+"</li>";
							break;
						case "workspaces":
							resultHtml += "<li class='heading'><span class='ficon-client'></span>"+data.results[i].heading+"</li>";
							break;
						case "tasks":
							resultHtml += "<li class='heading'><span class='ficon-task_dashboard_new'></span>"+data.results[i].heading+"</li>";
							break;
						case "requested_documents":
							resultHtml += "<li class='heading'><span class='ficon-file'></span>"+data.results[i].heading+"</li>";
							break;
						case "devices":
						case "assets":
						case "resources":
							resultHtml += "<li class='heading'><span class='ficon-assets'></span>"+data.results[i].heading+"</li>";
							break;
						case "software_models":
							resultHtml += "<li class='heading'><span class='ficon-software'></span>"+data.results[i].heading+"</li>";
							break;
						case "business_services":
							resultHtml += "<li class='heading'><span class='ficon-service_catalog'></span>"+data.results[i].heading+"</li>";
							break;
						case "application_groups":
						case "application_components":
							resultHtml += "<li class='heading'><span></span>"+data.results[i].heading+"</li>";
							break;
						default:
							resultHtml += "<li class='heading'><span class='ficon-"+data.results[i].module_type+"'></span>"+data.results[i].heading+"</li>";						
							break;
					}
					jQuery("#result-wrapper").addClass("result-wrapper-all");
				}
				else if(jQuery.type(data.results[i].module_url) != "undefined"){
					var total = data.results[i].total;
					if(total > 5){
						resultHtml += "<li class='view_all'><a href = \""+ data.results[i].module_url +"?term="+ encodeURIComponent(data.results[i].term) + "\" data-pjax='#body-container'>View all ("+total+")</a></li>"
					}
				}
				else{
					if(result){
						var resultType = result.result_type,
							templateName = ["app/search/v2/templates/", resultType].join("");
						if ((resultType == "helpdesk_ticket") || (resultType == "helpdesk_note") || (resultType == "catalog_requested_item")){
							var idKey = (resultType == "helpdesk_ticket") ? "id" : (resultType == "catalog_requested_item" ?  "sr_id" : "notable_id");
							var ticketId = parseInt(result[idKey]); 
							if(jQuery.inArray(ticketId, $this.searchedTicketIds) < 0){
								resultHtml += (JST[templateName](result));
								$this.searchedTicketIds.push(ticketId);
							}
						}
						else {
							resultHtml += (JST[templateName](result));
						}
					}
				}
			}
			resultHtml += "</ul>";
			this.container.append(resultHtml);
		},
		afterComplete: function(){
			jQuery('#load-more').button('reset');
			var loadmore = this.container.data('loadMore');
			loadmore.opts.currentPage = this.searchResultsData().current_page;
		},
		destroy: function(){
			jQuery('body').off(this.namespace());
			this.searchedTicketIds = [];
		},
		asyncRender: function(){
			if(this.searchResultsData().results.length){
				window.search_page.processAndRenderResults();
				jQuery(".big-info").hide();
				jQuery("#result-wrapper").show();
			}
			else{
				jQuery('.search-sorting-wrapper #search-sort-menu').hide();
				jQuery("#result-wrapper").hide();
				jQuery(".big-info").show();
				jQuery(".searchlist-total-count").hide();
				jQuery("#ticket_pagination").html("<span class='disabled prev_page'><span class='ficon-chevron-previous'></span></span><span class='disabled next_page'><span class='ficon-chevron-next'></span></span>");
			}
		},
		loadMoreRender: function(data){
			SEARCH_RESULTS_PAGE.data = data;
			this.processAndRenderResults();
			this.afterComplete();
		}
	}
}(window.jQuery);