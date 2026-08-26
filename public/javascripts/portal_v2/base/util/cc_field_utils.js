var CcFieldUtils = {
	focusFirstOption: function(field) {
		var firstOption = field.querySelector('.power-select-option');
		if (!firstOption) return;

		firstOption.classList.add('hasFocus');
		field.querySelector('.search-select').setAria('activedescendant', firstOption.id);
	},
	
	highlightExternalEmails: function(field, externalEmailMap, isOverflown, valueListSelector) {
    var valueList = $(field).powerselect('valueList');

    valueList.forEach(function(value, index) {
      if (!externalEmailMap[value]) return;

			var valueList;
			if (valueListSelector)
				valueList = document.querySelector(valueListSelector);
			else
      	valueList = field.querySelector('.ps-multiselect-list');

      var valueElement = valueList.querySelector('li:nth-of-type(' + (index + 1) + ')');
      valueElement.classList.add('external-email');

			/*
			 * If the options container is not overflown, css tooltip is shown
			 * Otherwise, js tooltip is shown 
			 */
			if (!isOverflown) {
				valueElement.classList.add('fs-tooltip');
			}
      valueElement.setAttribute('data-fs-tooltip', I18n.t('portal.tickets.external_email_note'));
    });
	},

	getNewlyAddedValues: function(field, prevValueList) {
		var valueList = $(field).powerselect('valueList');

		return valueList.filter(function(value) {
      return prevValueList.indexOf(value) === -1; 
    });
	},

	updateExternalEmailMap: function(externalEmailMap, values, field, workspaceId) {
		var self = this;
		return new Promise(function(resolve) {
			if (!values.length) {
				resolve();
				return;
			}
	
			/**
			 * If only one value is added and if the value is the same as the selected option,
			 * isExternal property in the option is used to check if the email is an external email
			 * 
			 * Otherwise, the cc search results are fetched to check if the email is an external email
			 */
			if (values.length === 1) {
				var value = values[0];
				var selectedOption = $(field).powerselect('selectedOption');
	
				if (value === selectedOption.val) {
					externalEmailMap[value] = selectedOption.isExternal === true;
					resolve();
				} else {
					performServerCall({      
						url: API_URLS.ticket.ccSearch,
						data: function(value) {
							var obj = { query: value };
							if(workspaceId) {
								obj.belongs_to_workspace_ids = workspaceId;
							}
							return obj;
						},
						method: 'GET'
					})
						.then(function(data) {
							externalEmailMap[value] = self.getIsExternal(data.cc_emails, value);
						})
						.finally(resolve);
				}				
			}
	
			if (values.length > 1) {
				Promise.all(values.map(function(value) {
					return performServerCall({      
						url: API_URLS.ticket.ccSearch,
						data: function(value) {
							var obj = { query: value };
							if(workspaceId) {
								obj.belongs_to_workspace_ids = workspaceId;
							}
							return obj;
						},
						method: 'GET'
					})
						.then(function(data) {
							externalEmailMap[value] = self.getIsExternal(data.cc_emails, value);
						});
				}))	
					.finally(resolve);
			}
		});
	},

	getIsExternal: function(emailObjectList, value) {
		return emailObjectList.every(function(emailObject) {
			return emailObject.email !== value;
		});
	},

	setInputWidth: function(field) {
		var paddingOffset = 15;

    var fieldContainer = field.querySelector('.power-select-container');
    var inputElement = field.querySelector('.search-select');

    // Resetting the width of the input element
    inputElement.style.width = '0px';

    var remainingWidth = fieldContainer.offsetWidth - inputElement.offsetLeft;
    inputElement.style.width = remainingWidth - paddingOffset + 'px';
	},

	// Gets the templateData property for cc powerselect field
	getTemplateData: function(ccEmails, fieldSelector, canCcAnyEmail) { 
		var field = document.querySelector(fieldSelector);
		var result = [];	
		var addedPeople = $(field).powerselect("value");

		if (ccEmails.length) {
			ccEmails.forEach(function(user) {
				if (addedPeople.indexOf(user.email) === -1) {
					result.push({
						val: user.email,
						text: user.email,
						name: user.name,
						email: user.email
					});
				}
			})
		} 
		
		var email = field.querySelector('.search-select').value;
		var isEmailValid = isValidEmail(email);
		var isEmailNotAdded = addedPeople.indexOf(email) === -1;

		/* 
		External email option is shown in the dropdown if the following conditions are satisfied:
		canCcAnyEmail --> Can cc any email address checkbox is checked for the cc field
		isEmailValid --> The input value is a valid email id
		!result.length --> There are no search results for the input value
		isEmailNotAdded --> The email is not already added
		*/
		if(canCcAnyEmail && isEmailValid && !result.length && isEmailNotAdded) {
			result.push({
				val: email,
				text: email,
				email: email,
				isExternal: true
			});
		}

		return result;
	},

	updateHighLightExternalEmails: function(field, prevValueList, externalEmailMap, updateInputWidth, valueListSelector, isOverflown, workspaceId) {
		var self = this;
		var newlyAddedValues = this.getNewlyAddedValues(field, prevValueList);

    this.updateExternalEmailMap(externalEmailMap, newlyAddedValues, field, workspaceId)
      .finally(function() {
        self.highlightExternalEmails(field, externalEmailMap, isOverflown, valueListSelector);
				
				if (updateInputWidth)
					self.setInputWidth(field);
      });
	}
}