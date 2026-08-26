(function($){
	$.fn.multiSelectOptgroup = function(options) {

		var $multiDropdownContainer = $(this),
			$dropdownContainer,
			$optionGroupList,
			$noMatches,
			$selectedValuesContainer,
			$selectedValues,
			$searchFieldContainer,
			$searchField,
			selectedGroupsOption = {};

		if(options.getSelectedOptions) {
			return getSelectedValues();
		} else {
			init();
			bindEvents();
		}


		function init() {
			// dropdown template binding
			$multiDropdownContainer.html(HBSUtils.getTemplate('components/multiselect_optgroup')(options));

			$dropdownContainer = $multiDropdownContainer.find('#dropdown-options-container');
			$optionGroupList = $dropdownContainer.find('#option-group-list');
			$noMatches = $optionGroupList.find('.no-matches');
			$selectedValuesContainer = $multiDropdownContainer.find('#selected-values-container')
			$selectedValues = $selectedValuesContainer.find('#selected-values');
			$searchFieldContainer = $selectedValues.find('.search-field-container');
			$searchField = $searchFieldContainer.find('#search-field');

			setSelectedValues();
		}

		// set initially selected value
		function setSelectedValues() {
			options.optionsGroupData.forEach(function(dropdownData, i) {
				dropdownData.selectedDrodownValues.forEach(function(selectedOption) {
					$searchFieldContainer.before('<li data-id='+selectedOption.id+' data-key='+dropdownData.groupId+'><div class="option-name"></div><span class="ficon-close"></span>'+'</li>')
					$selectedValuesContainer.find('li[data-id="' + selectedOption.id + '"] .option-name').text(selectedOption.value);
				});
				selectedGroupsOption[dropdownData.groupId] = dropdownData.selectedDrodownValues.map(function(option){ return option.id });
				getOptions(dropdownData, i, false);
			});
			handleSearchFieldPlaceholder();
		}

		// get initial options or search results options
		function getOptions(dropdownData, i, isSearchApi) {
			var url;
			var $currentOptionGroup = $optionGroupList.find('li#option-group-'+i);
			var $optionGroupLoader = $currentOptionGroup.find('.loader-message');
			if(isSearchApi) {
				url = dropdownData.searchApiUrl+'?q='+$searchField.val()+'&per_page=3&page='+dropdownData.searchApiUrlPage++;
			} else {
				url =  dropdownData.initialApiUrl+dropdownData.initialApiUrlPage++;
			}
			$optionGroupLoader.removeClass('hide');
			privateApiAjax({
				url: url,
				dataType: 'json',
				type: 'get',
				success: function (response, status, responseHeader) {
					$optionGroupLoader.addClass('hide');
					dropdownData.hasMoreOptions = responseHeader.getResponseHeader('Link');
					var dropdownOptions = dropdownData.groupId == 'requester' ? response.requester_groups : response.groups;
					dropdownOptions.forEach(function(option){
						option.name = DOMPurify.sanitize(option.name);
					});
					addOptions(dropdownOptions, dropdownData.groupId, dropdownData.hasMoreOptions, i);
					handleEmptyOptionState();
					ItilUtil.determineDropdownExpandDirection($dropdownContainer, $selectedValuesContainer);
				}
			});
		}

		// creates options for each group
		var optionLists, noOfSelectedOption, optionClass, optionsContainer, isValueSelected, $viewMore, optionValue;
		function addOptions(dropdownOptions, groupId, hasMoreOptions, i) {
			optionLists = '';
			noOfSelectedOption = 0;
			dropdownOptions.forEach(function(option){
				// hide option if it is already selected
				isValueSelected = _.contains(selectedGroupsOption[groupId], option.id);
				isValueSelected && ++noOfSelectedOption;
				optionClass = groupId+'-'+option.id+(isValueSelected ? ' hide': '');
				optionValue = option.name || option.value;
				optionLists = optionLists + '<li class="'+optionClass+'" data-id='+option.id+' data-key='+groupId+'>'+ escapeHtml(optionValue)+'</li>';
			});
			optionsContainer = $optionGroupList.find('li#option-group-'+i+' .options-list')
			optionsContainer.append(optionLists);
			$viewMore = optionsContainer.siblings('.view-more');
			if(dropdownOptions.length == noOfSelectedOption){
				if(hasMoreOptions) {
					$viewMore.click();
				} else {
					$viewMore.addClass('hide');
					handleOptionGroupVisible(optionsContainer);
				}
			} else {
				$viewMore.toggleClass('hide', !hasMoreOptions);
				handleOptionGroupVisible(optionsContainer);
			}
		}

		function handleOptionGroupVisible(optionsContainer) {
			optionsContainer.parents('.option-group').toggleClass('hide', optionsContainer.find('li:not(.hide)').length == 0);
		}

		function getSelectedValues() {
			var selectedOptions = $multiDropdownContainer.find('#selected-values li:not(.search-field-container)');
			var $option, optionData, selectedValues = {};
			options.optionsGroupData.forEach(function(optionGroup){
				selectedValues[optionGroup.groupId] = [];
			})
			for(var i = 0; i < selectedOptions.length; i++) {
				$option = $(selectedOptions[i]);
				optionData = $option.data();
				selectedValues[optionData.key].push({
					id: optionData.id,
					value: $option.find('.option-name').text()
				});
			}
			return selectedValues;
		}

		function handleEmptyOptionState() {
			$noMatches.toggleClass('hide', $optionGroupList.find('li.option-group:not(.hide)').length > 0);
		}

		function handleSearchFieldPlaceholder() {
			if($selectedValues.find('li:not(.search-field-container)').length == 0) {
				$searchField.width('100%');
				$searchField.attr('placeholder', options.searchFieldPlaceholder);
			} else {
				$searchField.removeAttr('placeholder');
			}
		}

		function resetSearchField() {
			$searchField.val('');
			$searchField[0].style.width = '26px';
			$selectedValuesContainer.removeClass('focused');
		}

		function resetDropdownOptions() {
			var $optionGroup;
			options.optionsGroupData.forEach(function(dropdownData, i) {
				$optionGroup = $optionGroupList.find('#option-group-'+i);
				$optionGroup.data('searchEnabled', false);
				$optionGroup.find('.options-list').empty();
				dropdownData.initialApiUrlPage = 1;
				getOptions(dropdownData, i, false);
			});
		}

		var searchQuery = '';
		var isSearchInputCleared = true;
		function getFilteredOption() {
			searchQuery = $searchField.val();
			isSearchInputCleared = searchQuery.length == 0;
			if(searchQuery.length != 1) {
				options.optionsGroupData.forEach(function(dropdownData, i){
					clearOptions(i);
					$optionGroup.data('searchEnabled', !isSearchInputCleared); // data attribute used in view more button
					dropdownData[isSearchInputCleared ? 'initialApiUrlPage' : 'searchApiUrlPage'] = 1;
					getOptions(dropdownData, i, !isSearchInputCleared);
				});
			}
			if(isSearchInputCleared) {
				handleSearchFieldPlaceholder();
			} else {
				$searchField.removeAttr('placeholder');
			}
		}

		var $optionGroup;
		function clearOptions(i) {
			$optionGroup = $optionGroupList.find('#option-group-'+i);
			$optionGroup.find('.options-list').empty();
			$optionGroup.find('.view-more').addClass('hide');
		}

		function bindEvents() {

			var optionGroupData, dropdownData;
			$optionGroupList.find('.view-more').click(function() {
				optionGroupData = $(this).parents('li').data();
				dropdownData = options.optionsGroupData[optionGroupData.id];
				getOptions(dropdownData, optionGroupData.id, optionGroupData.searchEnabled);
			});
			// handler on selecting options
			$optionGroupList.find('.options-list').click(function(e) {
				var $selectedOption = $(e.target);
				if(e.target.nodeName == 'LI' && !$selectedOption.hasClass('search-field-container')) {
					var selectedOptionData = $selectedOption.data();
					var $optionsContainer = $selectedOption.parents('.option-group');
					// Safely construct the HTML string with escaped values
					$searchFieldContainer.before(
							'<li data-id="' + selectedOptionData.id + '" data-key="' + selectedOptionData.key + '">' +
									'<div class="option-name">' + escapeHtml($selectedOption.text()) + '</div>' +
									'<span class="ficon-close"></span>' +
							'</li>'
					);
				
					selectedGroupsOption[selectedOptionData.key].push(selectedOptionData.id);
					$(e.target).addClass('hide');
					$dropdownContainer.removeClass('show-dropdown');
					if($optionsContainer.find('.options-list li:not(.hide)').length == 0) {
						if($optionsContainer.find('.view-more').hasClass('hide')) {
							$optionsContainer.addClass('hide');
						} else {
							$optionsContainer.find('.view-more').click();
						}
					}
					handleSearchFieldPlaceholder();
					handleEmptyOptionState();
					if($searchField.val().length > 0) {
						resetDropdownOptions();
					}
					resetSearchField();
					ItilUtil.determineDropdownExpandDirection($dropdownContainer, $selectedValuesContainer);
				}
			});

			// handler on removing selected options
			$selectedValues.click(function(e){
				var $targetElm = $(e.target);
				if($targetElm.hasClass('ficon-close')) {
					e.stopPropagation();
					$dropdownContainer.removeClass('show-dropdown');
					var $seletedOptionToRemove = $targetElm.parent();
					var removedOptionData = $seletedOptionToRemove.data();
					var selectedOptionGroup = selectedGroupsOption[removedOptionData.key];
					selectedOptionGroup.splice(selectedOptionGroup.indexOf(removedOptionData.id), 1);
					var $removedOptionInGroup = $optionGroupList.find('.'+removedOptionData.key+'-'+removedOptionData.id);
					var $removedOptionGroup = $removedOptionInGroup.parents('.option-group');
					$removedOptionInGroup.removeClass('hide');
					$seletedOptionToRemove.remove();
					if($removedOptionGroup.hasClass('hide')) {
						$removedOptionGroup.removeClass('hide');
					}
					handleEmptyOptionState();
					if($searchField.val().length > 0) {
						resetSearchField();
						resetDropdownOptions();
					}
					handleSearchFieldPlaceholder();
					if($selectedValues.find('li:not(.search-field-container)').length == 0) {
						$searchField.click();
					}
					ItilUtil.determineDropdownExpandDirection($dropdownContainer, $selectedValuesContainer);
				}
			});

			$selectedValuesContainer.click(function(){
				$(this).find('#search-field').focus();
			});
	
			var targetNotInSelectedValuesContainer, targetNotInDropdownContainer;
			$(document).on('click.multiSelectOptGroup', function(e) {
				targetNotInSelectedValuesContainer = $selectedValuesContainer.has(e.target).length === 0 && !$selectedValuesContainer.is(e.target);
				targetNotInDropdownContainer = !$dropdownContainer.is(e.target) && $dropdownContainer.has(e.target).length === 0;
				// if the target of the click isn't inside the dropdown container and not inside the selected values container hide the dropdown
				if($dropdownContainer.hasClass('show-dropdown') && targetNotInDropdownContainer && targetNotInSelectedValuesContainer) {
					$dropdownContainer.removeClass('show-dropdown');
					if($searchField.val().length > 0) {
						resetDropdownOptions();
					}
					resetSearchField();
					handleSearchFieldPlaceholder();
				}
			});

			var searchInputWidth, key, searchQuery, lastSelectedValue, canClearSelectedValues = true, filterOptions = _.debounce(getFilteredOption, 300);
			$searchField.on('input', function() {
				if(!$dropdownContainer.hasClass('show-dropdown')) {
					$dropdownContainer.addClass('show-dropdown');
				}
				// increase search input width based on the input text
				searchInputWidth = this.value.length * 15;
				if($selectedValuesContainer.width() >= searchInputWidth) {
					this.style.width = searchInputWidth+'px';
				}
				filterOptions();
			}).on('focus', function() {
				$selectedValuesContainer.addClass('focused');
				$dropdownContainer.addClass('show-dropdown');
				$dropdownContainer.scrollTop(0);
			}).on('keydown', function(e) {
				key = e.keyCode || e.charCode;
				lastSelectedValue = $searchFieldContainer.prev();
				if(key == ItilUtil.KEYS.BACKSPACE || key == 46 ) {
					searchQuery = $searchField.val();
					if(searchQuery.length == 0 && lastSelectedValue.length > 0 && canClearSelectedValues) {
						$dropdownContainer.removeClass('show-dropdown');
						lastSelectedValue.find('.ficon-close').click();
					}
				}
			}).on('keyup', function(){
				canClearSelectedValues = $searchField.val().length == 0;
			});

			$(document).on('scroll.multiSelectOptGroup', _.debounce(ItilUtil.determineDropdownExpandDirection.bind(window, $dropdownContainer, $selectedValuesContainer), 300));

			$(document).on("pjax:start.multiSelectOptGroup", function() {
				$(document).off(".multiSelectOptGroup");
			});
		}

	};

})(jQuery);
