(function ($) {
	'use strict';

	var keywords = $.map(window.adminSearchKeywords, function (value, key) {
		return { value: key, data: value };
	});

	// ========== NEW UI (without results dropdown + only gray bg on hover) =========

	var adminSearchInput = $('body.admin-home-page:not(.admin-old-ui) #admin_search').autosuggester({
		lookup: keywords,
		triggerSelectOnValidInput: false,
		appendTo: '#suggestions-container',
		minChars: 2,

		// NOTE: As per new UI, though this is not needed for the search result item click action, (since no search dropdown at all)
		// its mandatory for the RIGHT key action (which does auto-navigation to the best(starts with + first) matching result in the possible results list.
		onSelect: function (suggestion) {
			$('<a></a>')
				.attr('href', suggestion.data[0])
				.appendTo('body')
				.get(0)
				.click();
		},

		// New callback function added to the plugin, to support custom empty state pages
		emptyResult: function (searchTerm) {
			$('#Pagearea').addClass('admin-search-no-results');
			
			var noResultsContainer = $('.admin-search-no-results-container');
			if (noResultsContainer.length === 0) {
				var noContentHtml =
					'<div class="admin-search-no-results-container">' +
						'<div class="no-results-img"></div>' +
						'<div class="no-results-text">' +
							I18n.t('js_translations.admin_search_no_results_new', {
								search_term: escapeHtml(searchTerm),
							}) +
						'</div>' +
					'</div>';
				$(noContentHtml).appendTo('#Pagearea');
			}
		},

		lookupFilter: function (suggestion, query, queryLowerCase) {
			var query = queryLowerCase.split(' '),
				keyword = suggestion.value.toLowerCase().trim(),
				meta = suggestion.data[2],
				matchCount = 0;

			for (var t = 0; t < query.length; t++) {
				var term = query[t];
				// checks match occurence in Keyword
				if (keyword.indexOf(term) > -1) {
					matchCount++;
					continue;
				}

				// checks match occurence Keyword metas
				if (meta && typeof meta === 'object') {
					for (var m = 0; m < meta.length; m++) {
						var kwMeta = meta[m];

						if (kwMeta.toLowerCase().trim().indexOf(term) > -1) {
							matchCount++;
							break;
						}
					}
				}
			}
			return matchCount === query.length;
		},

		formatResult: function (suggestion, currentValue) {
			var patn = new RegExp(suggestion.value, 'gi'),
				curAdminItem = $('.' + suggestion.data[1]).parentsUntil(
					'.admin_icons',
					'li'
				);

			if (patn.test(currentValue)) {
				curAdminItem.removeClass('hide');
				return suggestion.value;
			}

			curAdminItem.removeClass('hide');
			return suggestion.value;
		},

		onHint: function (hint) {
			$('#admin_search_hint').val(hint);
		},

		onSearchStart: function () {
			var that = this;

			if (that.el.val().trim().length >= that.options.minChars) {
				$('.admin_icons').children('li').addClass('hide');
				$('#Pagearea').addClass('admin-search-active');
			} else {
				$('.admin_icons').children('li').removeClass('hide');
				$('#Pagearea').removeClass('admin-search-active');
			}

			$('.admin-search-no-results').removeClass('admin-search-no-results');
			$('.last-visible-item').removeClass('last-visible-item');
			$('.admin-search-no-results-container').remove(); // remove empty state dom
		},

		onSearchComplete: function () {
			// Hide/show the section, if section is empty
			$('ul.admin_icons').each(function () {
				var hideParent = false;
				var $ul = $(this);

				$ul.children().each(function () {
					var $li = $(this);

					if (!$li.hasClass('hide')) {
						hideParent = true;
						return false;
					}
				});

				if (hideParent) {
					$(this).parent().removeClass('hide');
				} else {
					$(this).parent().addClass('hide');
				}
			});

			/* TODO: New Admin UI Flag Check */
			var $adminSections = $('.admin');
			$adminSections.each(function () {
				var $admin = $(this);
				var $subSections = $admin.find('.sub-section');
				if ($subSections.length) {
					var isAllSubSectionsHidden = $subSections
						.toArray()
						.every(function (el) {
							return el.classList.contains('hide');
						});
					isAllSubSectionsHidden
						? $admin.addClass('hide')
						: $admin.removeClass('hide');
				} else {
					var isAllLiHidden = $admin
						.find('li')
						.toArray()
						.every(function (el) {
							return el.classList.contains('hide');
						});
					isAllLiHidden ? $admin.addClass('hide') : $admin.removeClass('hide');
				}
			});

			$('.admin:visible:last').addClass('last-visible-item');
			/* --------- */
		},

		addEvents: function (container, suggestionSelector, selected) {
			var obj = this,
				searchInpt = obj.el;

			// Events for Search input
			searchInpt.on({
				'keyup.autosuggester': function (ev) {
					var that = this;

					if ($(this).val().trim().length < 1) {
						$('.as-clear').unbind('click').hide();
						return false;
					}

					// Clear search field
					if (!$('.as-clear').is(':visible')) {
						$('.as-clear')
							.css({ display: 'inline-block' })
							.bind('click', function (ev) {
								ev.preventDefault();
								$('#Pagearea').removeClass('admin-search-active');
								$('.admin-search-no-results').removeClass(
									'admin-search-no-results'
								);
								$('.last-visible-item').removeClass('last-visible-item');
								$('.admin-search-no-results-container').remove(); // remove empty state dom
								$('.admin_icons li, .admin, .sub-section').removeClass(
									'hide blur'
								);
								$(that).val('').trigger('focus');
								$(this).hide();
							});
					}
				},
			});
		},
	});

	var initSearchFromQuery= function(){
		var queryParam = new URLSearchParams(window.location.search);
		if(adminSearchInput && queryParam.get('search')){
			adminSearchInput.val(queryParam.get('search'));
			//*Using keyup instead of change as 'clear' button with the handler is attached only on keyup
			adminSearchInput.trigger('keyup').trigger('focus');
		} 
	}

	// To handle scroll related issue with sticky header (indefinite banner flicker issue on page scroll)
	var triggerStickyRecalc = function () {
		$('body.admin-home-page:not(.admin-old-ui) .admin-header-new').trigger('sticky_kit:recalc');
	};

	triggerStickyRecalc();
	
	initSearchFromQuery();

	$(window).on('bannerLoaded', function () { triggerStickyRecalc(); });

})(jQuery);