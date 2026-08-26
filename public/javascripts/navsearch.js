jQuery(document).ready(function(){
	var currentactive,
      position   		= -1, 
      insideSearch 	= false,
			currentString = "",
			focusTimeOutID = 0,
			resultsTimeOutID = 0;

	callbackToSearch = function(string, search_url){
		// TODO [CLEANUP_CLASSIC_UI]: Will be removed when classic UI is deprecated
		var $loader = jQuery('body').hasClass('classic-ui') ? jQuery('#SearchBar') : jQuery('.modern-search-loader');
		$loader.addClass('sloading loading-small loading-right');
		jQuery('#SearchResultsBar .results').hide().find('li.spotlight_result,> a').remove();
  	    jQuery.ajax({ url: search_url+string,
  	    				dataType: 'json',
  	    				data: {suggest : true},
						success: function(data){
							if(string == encodeURIComponent($("header_search").value)) {
								jQuery("#SearchResultsBar").css("display", "inline"); 
								position   = -1;
								appendResults(data);
                			}
							$loader.removeClass('sloading loading-small loading-right');
						}});
    }

    appendResults = function(data){
			jQuery("#SearchResultsBar .nav_search_section").hide();
    	var resultHtml = {}
    	var search_results = data.results
    	if(search_results.length == 1){ //length =1 due to Heading Object being sent always
    		jQuery('.results_info .results').html('<li class="spotlight_result"><p class="no_search_results_container"><span class="no_matching_search_results"></span><span class="no_search_results_text" aria-live="polite">'+data.no_results_text+'</span></p></li>');
			}
    	for(var i = 1; i < search_results.length; ++i) {
    		var result = search_results[i];
    		if(result) {
    			var result_type = result.result_type;
    			var show_view_all = result.total ? (result.total > 3) : (result.module_total > 10);
                var total = result.total ? result.total : result.module_total;
    			if(result_type == "view_all"){
    				if(show_view_all){
    					resultHtml[result.module_type] = resultHtml[result.module_type] + "<li class='spotlight_result view_all'><a href='" + result.module_url +"?term="+ encodeURIComponent(result.term).replace(/'/g, '%27')+"'> View all ("+total+") </a></li>";
    				}
    			}
    			else{
    				resultHtml[result_type] = (typeof(resultHtml[result_type]) == "undefined" ? "" : resultHtml[result_type] ) + 
									    	JST["app/search/v2/templates/spotlight_result"](result)
    			}
					jQuery("#sr-search-context").text(I18n.t('js_translations.admin_results_found', {count:total}));
    		}
		}
			var searchContext = document.body.getAttribute('data-search');
			var priorityContainer = jQuery('#nav_search_priority_container');
			priorityContainer.empty();
    	for(var key in resultHtml){
				if (searchContext === key) {
					jQuery('#SearchResultsBar .'+key+'_results').clone().appendTo(priorityContainer);
					priorityContainer.find('.results').append(resultHtml[key]);
				}
				else {
					jQuery('#SearchResultsBar .'+key+'_results .results').append(resultHtml[key]);
				}
			}
    	if(data.more_results_text){
    		var more_results_url = data.more_results_url.length > 0 ? data.more_results_url : "/search/all"
    		var more_results_html = '<a href="'+more_results_url+'?term='+encodeURIComponent(data.term).replace(/'/g, '%27')+'">'+data.more_results_text+'</a>'
    		jQuery('.results_info .results').html('<li class="spotlight_result">'+more_results_html+'</li>');
    	}
    	if(search_results[0].heading == false && search_results.length != 1){
    		jQuery("#SearchResultsBar ul.results").filter(function(){return jQuery(this).find('li.spotlight_result').length > 0; }).parent().hide();
    	}
    	else{
    		jQuery("#SearchResultsBar ul.results").filter(function() {
					return jQuery(this).find('li.spotlight_result').length > 0;
				}).show();
    	}
		jQuery("#SearchResultsBar .nav_search_section").filter(function(){return jQuery(this).find('li.spotlight_result').length > 0; }).show();
    }

    var handleFullSearch = function() {

      var searchKey = encodeURIComponent(jQuery('#header_search').val().trim());
      var url = jQuery('.nav_search').attr('action')+'?term='+searchKey;
	  var recent_string = jQuery('#header_search').val().trim().replace(/^\s+|\s+$/g, "");
	  // TODO [CLEANUP_CLASSIC_UI]:  Will be removed when classic UI is deprecated
	  var $loader = jQuery('body').hasClass('classic-ui') ? jQuery('#SearchBar') : jQuery('.modern-search-loader');
	  if(recent_string != "")
		setRecentSearch(recent_string);
      window.pjaxify(url);
      $loader.removeClass('sloading loading-small loading-right');
      jQuery("#SearchBar .ficon-close").trigger("click");
      position = -1;
      currentactive= undefined;
    }

		var collapseSearch = function(event) {
			if (!($J.contains(document.getElementById("SearchBar"), event.target))) {
				hideSearchBar();
			}
		}

		var hideSearchBar = function() {
			$J(".header-buttons").fadeIn(500);
			$J("#SearchResultsBar").hide();
			$J("#SearchBar").removeClass("active");
			$J("#header_search").removeClass('focused');
			$J("#header_search").val("");
			$J("#recentSearchesBar").hide();
			$J("#navSearchInfo").hide();
			$J(document).off("click", collapseSearch);
		}

			$J(document).off('mouseenter', "#SearchResultsBar a");
			$J(document).on({
				mouseenter: function(){
					$J(currentactive).removeClass("active");
					currentactive = $J(this).addClass("active");
				},
				click: function(){
					hideSearchBar();
				}
			}, "#SearchResultsBar a");
			
			$J(document).on({
        mouseenter:
           function()
           {
           	insideSearch = true;
           },
        mouseleave:
           function()
           {
           	insideSearch = false;
           }
       }, "#SearchResultsBar,#SearchBar,#recentSearchesBar,#navSearchInfo");
			$J(document).on("keydown", function(e) {
				if((e.which || e.keyCode) === ItilUtil.KEYS.ESC) {
					hideSearchBar();
				}
			});	
			
			$J(".header-buttons").find('button, a').on('focus', function() {
				$J(".header-buttons").removeClass("visually-animate-hidden");
			})
			$J("#header_search").bind("focusout", function(ev){
				$J("#SearchBar").removeClass("search_focus");
				setTimeout(function() {
					if (!$J(document.activeElement).parents(".nav_search_results").length) {
						$J(".header-buttons").removeClass("visually-animate-hidden");
					}
					else {
						$J('.nav_search_results').on('focusout.forHeaderBtns', function () {
							setTimeout(function () {
								if (!$J(document.activeElement).parents(".nav_search_results").length && !$J(document.activeElement).hasClass('header_search')) {
									$J(".header-buttons").removeClass("visually-animate-hidden");
									$J('.nav_search_results').off('focusout.forHeaderBtns');
								}
							}, 100);
						});
					}
				}, 100);
			});
			$J("#SearchBar").on("click", function(ev) {
				$J("#header_search").focus();
			});
			$J("#header_search").bind("focusin", function(ev){
				$J(document).on("click", collapseSearch);
				$J("#SearchBar").addClass("search_focus");
				
				$J(".header-buttons").addClass("visually-animate-hidden");

				$J("#header_search").addClass('focused');
				searchString = this.value.replace(/^\s+|\s+$/g, "");
				if(searchString != '' && jQuery('#SearchResultsBar li').hasClass('spotlight_result')){
					$J("#SearchResultsBar").css("display", "inline");
				}
				if(searchString == ""){
					var recent_searches = getRecentSearch();
					if(recent_searches.length < 1){
						jQuery("#recentSearchesBar").hide();
						resultsTimeOutID = setTimeout(function(){
							jQuery("#navSearchInfo").show();
						}, 300);
					}
					else{
						jQuery("#navSearchInfo").hide();
						resultsTimeOutID = setTimeout(function(){
							jQuery("#recentSearchesBar .recent_search li.recent_results").remove();
							showRecentSearches(recent_searches);
						},400);
					}
				}
			}); 


			jQuery("#SearchBar").on("focusin", "a, input", function() {
				clearTimeout(focusTimeOutID);
			});

			jQuery("#SearchBar").on("focusout", "a, input", function() {
				focusTimeOutID = setTimeout(function() {
					hideSearchBar();
				}, 200);
				clearTimeout(resultsTimeOutID);
			});


			var move = function(diff,parent){
				searchlist 	= $J(parent);
				$J(currentactive).removeClass("active");
				position = Math.min((searchlist.size()-1), Math.max(-1, position + diff));
				currentactive =  (position == -1) ? undefined : $J(searchlist.get(position)).addClass("active"); 
			};
			
			var executeAction = function (keyCode){
				 switch (keyCode) {
					case 40:
						if(jQuery("#SearchResultsBar:visible").length)
							move(1,"#SearchResultsBar a");
						else
							move(1,"#recentSearchesBar li.recent_results");
						break;
					case 38:
						if(jQuery("#SearchResultsBar:visible").length)
							move(-1,"#SearchResultsBar a");
						else
							move(-1,"#recentSearchesBar li.recent_results");
						break;
				}
			} 
			
			$J("#header_search").bind("keyup", function(e){
				 switch (e.keyCode) {
				 	case 40:
					case 38:
						e.preventDefault();
						executeAction(e.keyCode);
						break;
					case 13:
						e.preventDefault();
						break;
					case undefined:
						currentString="";
					default:
						searchString = this.value.trim().replace(/^\s+|\s+$/g, "");
						search_url = $J(this).data('url') + "?term=";
						if(searchString != '' && searchString.length > 1 && currentString != searchString){
							delay(function(){
								jQuery("#recentSearchesBar").hide();
								jQuery("#navSearchInfo").hide();
								callbackToSearch(encodeURIComponent(searchString), search_url);
								currentString = searchString;
						    }, 450 );
						}else if(currentString == searchString){
							if(searchString != '' && jQuery('#SearchResultsBar li').hasClass('spotlight_result')){
								$J("#SearchResultsBar").css("display", "inline");
								jQuery("#recentSearchesBar").hide();
								jQuery("#navSearchInfo").hide();
								$J("#SearchResultsBar ul.results").filter(function(){return jQuery(this).find('li.spotlight_result').length > 0; }).show();
							}
						}else{
							jQuery("#SearchResultsBar").hide();
							var recent_searches = getRecentSearch();
							jQuery("#recentSearchesBar .recent_search li.recent_results").remove();
							if(recent_searches.length < 1){
								jQuery("#recentSearchesBar").hide();
								jQuery("#navSearchInfo").show();
							}
							else{
								jQuery("#navSearchInfo").hide();
								showRecentSearches(recent_searches);
							}
						}
						// $J("#SearchResultsBar").css("left", (jQuery("#SearchBar").offset().left)+"px");
					break;
				}
			});

      jQuery('body').on('submit', '.nav_search', function(ev){ 
        ev.preventDefault();
        if(currentactive != undefined){
        	if(currentactive.hasClass("recent_results")){
        		currentactive.trigger("click");
        	}
        	else
        		window.location.href=$J(currentactive).attr("href");
        }
        else{
          // delay if itam route
          if(window.location.pathname.includes('/itam/') && window.FSVueAppReady && window.setRefreshVueRoot) {
            window.setRefreshVueRoot(false);
            delay(function(){
              handleFullSearch();
            }, 1000);
          } else {
            delay(function(){
              handleFullSearch(); 
            }, 450);
          }
        }
      });

	if(window.localStorage && !localStorage.getItem('recent-search-strings')){
		var initSearchArray = [];
		localStorage.setItem('recent-search-strings', ItilUtil.protoJSONStringify(initSearchArray));
	}

	function setRecentSearch(id){
	   	if(window.localStorage){
			var recent = localStorage.getItem('recent-search-strings') ? JSON.parse(JSON.parse(localStorage.getItem('recent-search-strings'))) : [],
			SearchIndex = recent.indexOf(id);
			if(recent.length > 9){
				recent.pop();
			}
			if(SearchIndex === -1){
				recent.unshift(id);
			}else{
				recent.splice(SearchIndex, 1);
				recent.unshift(id);
			}
			localStorage.setItem('recent-search-strings', ItilUtil.protoJSONStringify(recent));
	   	}
	}
	function getRecentSearch(){
		if(window.localStorage && localStorage.getItem('recent-search-strings')){
			return JSON.parse(JSON.parse(localStorage.getItem('recent-search-strings')));
		}
	}
	function showRecentSearches(recentSearches) {
		var recentSearchList = document.getElementById('recent_search_list');
		recentSearches.forEach(function (searchItem) {
			var searchListItem = document.createElement('li');
			searchListItem.className = 'recent_results';
			var searchLink = document.createElement('a');
			searchLink.href = 'javascript:void(0)';
			searchLink.innerText = searchItem;
			searchListItem.appendChild(searchLink);
			recentSearchList.appendChild(searchListItem);
		});
		jQuery("#recentSearchesBar").show();
	}

	jQuery(document).on("click","#recentSearchesBar li.recent_results",function(){
		jQuery('#header_search').val(jQuery(this).text().trim());
    // delay if itam route
    if(window.location.pathname.includes('/itam/') && window.FSVueAppReady && window.setRefreshVueRoot) {
      window.setRefreshVueRoot(false);
        setTimeout(() => {
          handleFullSearch();
        }, 1000);
    } else {
      handleFullSearch();
    }
	});

	jQuery(document).on("click","#recentSearchesBar .recent_clear",function(){
		if(window.localStorage && localStorage.getItem('recent-search-strings') ){
			var initSearchArray = [];
			localStorage.setItem('recent-search-strings', ItilUtil.protoJSONStringify(initSearchArray));
			jQuery("#recentSearchesBar").hide();
			jQuery("#navSearchInfo").show();
		}
	});
})
