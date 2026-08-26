(function( $ ){
	$.fn.showAsDynamicMenu = function(){

		this.each(function(i, node){

			$(node).bind("click", function(ev){
				ev.preventDefault();
				ev.stopPropagation();
				var menuid;
				//Dynamic Menu count is just used to give an ID to the menus, so that they can be hidden properly.
				if($(node).data("static-menu") && $(node).data("menuid")){
					menuid = $(node).data("menuid");
					var menu_container = $("#menu_"+menuid);
					//handled for change table statuses
					if(!menu_container.length || $(node).data('change-statuses')){
						menu_container.length && menu_container.remove();
						menu_container = prepareEmptyMenu(menuid);
						menu_container.addClass("static_menu");
						$("body").append(menu_container);
						if (typeof($(node).data('options-url')) != 'undefined' &&  $(node).data('options-fetched') != '' ) {
							loadFromAjax(node,menuid);
						} else {
							loadFromDOM(node,menuid);
						}
					}
					menu_container.data('parent',$(node));
					var isRTL = $("html").attr("dir") === "rtl";
					var parentOffset = $(node).offset();
					var menuOffset = $(this).data('menu-offset')
					var leftOffset = (menuOffset) ? menuOffset : 0;

					if(isRTL){
						menu_container.css({top: parentOffset.top + $(node).height(), left: parentOffset.left + $(node).width() - menu_container.width()});
					}else{
						menu_container.css({top: parentOffset.top + $(node).height(), left: parentOffset.left + leftOffset});
					}
					var text_to_match = $(node).children('.result').first().text().trim();
					setActiveElementStyle(menuid, text_to_match);
					setTimeout(function(){
						menu_container.find(".contents").scrollTop(0);
						menu_container.find('.no_results').addClass('hide');
					})
				}else if ($(node).data('options-fetched') != true) {
					menuid = getNewMenuId();

					var menu_container = prepareEmptyMenu(menuid);
					menu_container.data('parent',$(node));
					menu_container.insertAfter($(node));

					$(node).data('menuid', menuid);
					if (typeof($(node).data('options-url')) != 'undefined' &&  $(node).data('options-fetched') != '' ) {
						loadFromAjax(node,menuid);
					} else {
						loadFromDOM(node,menuid);
					}
				} else {
					menuid = $(node).data('menuid');
				}

				var menu = $('#menu_' + menuid);
				menu.show().css('visibility','visible');
				$(document).data({ "active-menu": true, "active-menu-element": menu, "active-menu-parent": node });
				
				$(node).addClass("selected");

				showAllOptions(menuid);
				setFocusOnSearch(menuid);
				setFirstElementActive(menuid);
			});
		});

		var getNewMenuId = function() {
			if (typeof($(document).data('dynamic-menu-count')) == "undefined") {
				$(document).data('dynamic-menu-count',0);
			}
			var menuid = $(document).data('dynamic-menu-count') + 1;
			$(document).data('dynamic-menu-count',menuid);

			return menuid;
		}

		var prepareEmptyMenu = function(menuid) {
			return $('<div>').attr('id',"menu_" + menuid)
							.addClass('sloading loading-small  fd-ajaxmenu')
							.html('<div class="contents"></div>');
		}

		var loadFromAjax = function(node, menuid) {
			var url = $(node).data('options-url');
			var text_to_match = $(node).children('.result').first().text();
			if(window.dyn_menu_cache && window.dyn_menu_cache[url]){
				var template = HBSUtils.getTemplate('table_view/dyn_menu')({type:$(node).data("type"), options: window.dyn_menu_cache[url]});
				loadContent(menuid, template, text_to_match);
				$(node).data('options-fetched',true);
			}else{
				$.ajax({
					url: $(node).data('options-url'),
					beforeSend: function(jqXHR, settings){
						if(window.APP_ENV === "development"){
							settings.crossDomain = true;
							settings.xhrFields = { withCredentials: true }
						}
					},
					success: function (data, textStatus, jqXHR) {
						if(typeof data == "object"){
							//handled for change table statuses
							if(!($(node).data('change-statuses'))){
								window.dyn_menu_cache  = window.dyn_menu_cache || {};
								window.dyn_menu_cache[url] =  data;
							}
							var template = HBSUtils.getTemplate('table_view/dyn_menu')({type:$(node).data("type"), options: data});
							loadContent(menuid, template, text_to_match);
							jQuery(document).on("pjax:start", function(e) {
								window.dyn_menu_cache = {};
								$('#menu_' + menuid).remove();
							});
						}else{
							loadContent(menuid, data, text_to_match);
						}
						$(node).data('options-fetched',true);
					}
				});
			}
		}

		var loadFromDOM = function(node,menuid) {
			var text_to_match = $(node).children('.result').first().text();
			loadContent(menuid, $($(node).data('options')).html(), text_to_match, node);
			$(node).data('options-fetched',true);
		}

		var loadContent = function(menuid, contents, text_to_match, node) {
			var content_element = $('#menu_' + menuid).find('.contents').first(),
				$node = $(node);
			
			// Change statuses
			if($node.hasClass('change-state-menu')){
				jQuery.ajax({
				    url: '/itil/changes/'+$node.closest('tr').attr('data-ticket')+'/possible_states.json',
				    success: function (data) {
						content_element.html(contents).find('a[data-value]').hide().attr('status-item','');
				      	jQuery.each(data.possible_states, function(k, v){
				      		content_element.find('a[data-value="'+k+'"]').show().removeAttr('status-item');
				      	});
						$('#menu_' + menuid).removeClass('sloading loading-small');
						addSearch(menuid, text_to_match, content_element, '.seperator, [status-item]')
				  	}
				});
			}
			else{
				$('#menu_' + menuid).removeClass('sloading loading-small');
				content_element.html(contents);

				addSearch(menuid, text_to_match, content_element, '.seperator')
			}
		}

		var addSearch = function(menuid, text_to_match, content_element, exclude_elm){
			setActiveElementStyle(menuid, text_to_match);

			initSearchBox(menuid);
			// setFirstElementActive(menuid);
			if (content_element.children().not(exclude_elm).length > 10) {
				$('#menu_' + menuid ).addClass('hasSearch');
			} else {
				$('#menu_' + menuid).removeClass('hasSearch');
			}

			initElementHover(menuid);
		}

		var setActiveElementStyle = function(menuid, text_to_match) {
			text_to_match = text_to_match.trim();
			var match_found = false;
			$('#menu_' + menuid + ' .contents').children().removeClass("active").each(function(i) {
				if (!match_found && $(this).data('text') == text_to_match || $(this).text().trim() == text_to_match) {
					$(this).addClass('active').prepend('<span class="icon ticksymbol"></span>');
					match_found = true;
					setFirstElementActive(menuid);
				}
			});
		}

		var setFocusOnSearch = function(menuid) {
			$('#menu_' + menuid + ' .menu_search').val('').focus();
		}

		var initSearchBox = function(menuid) {

			var txt_box_container = $('<div class="search_container"><input class="menu_search" type="text" placeholder="Search" /> </div>');

			$('#menu_' + menuid ).prepend(txt_box_container);
			var no_results = $('<div class="no_results hide"> No matches found </div>');
			$('#menu_' + menuid ).append(no_results);

			var txt_box = $('#menu_' + menuid + ' .menu_search');
			txt_box.bind('keydown, keypress', function(e){
				if(e.keyCode == 13) 
					return false;
			});
			txt_box.bind('keyup',function(e) {
				switch (e.keyCode) {
					case 40:
					case 38:
					case 13:
						e.preventDefault();
						e.stopPropagation();
						executeAction(e.keyCode, menuid);
						return false;
					break;

					default:
						var search_txt = txt_box.val().trim();
						regex = new RegExp(search_txt,"i");
						var content_element = $('#menu_' + menuid + ' .contents');
						if (search_txt != '') {
							$('#menu_' + menuid + ' .contents .selected').removeClass('selected');
							$('#menu_' + menuid ).data('currentactive','');
							content_element.find('.seperator').addClass('hide');
							$('#menu_' + menuid + ' .contents').children().not('.seperator').each(function(i) {
								if ($(this).text().search(regex) == -1){
									$(this).addClass('hide')
								} else {
									$(this).removeClass('hide');
								}
							});
							var searchlist 	= $('#menu_' + menuid + ' .contents a').not('.hide');
							
							if (searchlist.length == 0) {
								$('#menu_' + menuid + ' .no_results').removeClass('hide');
							} else {
								$('#menu_' + menuid + ' .no_results').addClass('hide');
							}
						} else {
							$('#menu_' + menuid + ' .no_results').addClass('hide');
							content_element.children().removeClass('hide');
							content_element.find('.seperator').removeClass('hide');
							deselectActiveElement(menuid);
						}
						setFirstElementActive(menuid);
					break;
				}
			});
		}

		var initElementHover = function(menuid) {
			$('#menu_' + menuid + ' .contents a').live('mouseover',function(ev) {
				deselectActiveElement(menuid);
				var searchlist 	= $('#menu_' + menuid + ' .contents a').not('.hide');

				var currentactive = $(this).addClass('selected');
				var position = searchlist.index(currentactive);

				$('#menu_' + menuid ).data('currentactive',currentactive);
				$('#menu_' + menuid ).data('selection_position', position);

			});
		}

		var executeAction = function(keyCode, menuid) {
			switch (keyCode) {
				case 40:
					moveActiveElement(1, menuid); 
				break;

				case 38:
					moveActiveElement(-1, menuid); 
				break;

				case 13:
					var currentactive = $('#menu_' + menuid ).data('currentactive');
					if ($('#menu_' + menuid ).data('currentactive') != '') {
						currentactive.trigger("click");
					}
				break; 
			}
		}

		var setFirstElementActive = function(menuid) {
			deselectActiveElement(menuid);
			var searchlist 	= $('#menu_' + menuid + ' .contents a').not('.hide');
			
			var currentactive = $(searchlist.get(0)).addClass("selected");

			$('#menu_' + menuid ).data('currentactive',currentactive);
			$('#menu_' + menuid ).data('selection_position', 0);
		}

		var showAllOptions = function(menuid) {
			$('#menu_' + menuid + ' .contents .hide').removeClass('hide');
		}

		var deselectActiveElement = function(menuid) {
			var currentactive = $('#menu_' + menuid ).data('currentactive');
			$(currentactive).removeClass("selected");
			$('#menu_' + menuid ).data('selection_position', 0);
			$('#menu_' + menuid ).data('currentactive',undefined);
		}

		var moveActiveElement = function(offset, menuid) {
			var searchlist 	= $('#menu_' + menuid + ' .contents a').not('.hide');
			var currentactive = $('#menu_' + menuid ).data('currentactive');
			var position = $('#menu_' + menuid ).data('selection_position');
			position = typeof(position) == 'undefined' ? -1 : position;

			$(currentactive).removeClass("selected");
			position = Math.min((searchlist.size()-1), Math.max(0, position + offset)); 
			currentactive = $(searchlist.get(position)).addClass("selected"); 

			if (offset > 0 && position > 15 ) {
				$('#menu_' + menuid + ' .contents').get(0).scrollTop += 20;
			} else {
				$('#menu_' + menuid + ' .contents').get(0).scrollTop -= 20;
			}
			$('#menu_' + menuid ).data('currentactive',currentactive);
			$('#menu_' + menuid ).data('selection_position', position);
		}

	}

})( jQuery );