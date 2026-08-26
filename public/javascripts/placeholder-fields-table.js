
var MODULES = {
  ASSETS: "assets"
};

var INITIAL_PAGE = 1;
var API_PER_PAGE = 1000;

var PLACEHOLDER_FIELDS_META = {
  DROPDOWN_LIMIT: 50,
  MAX_FIELDS: 4
};

var assetFields = [];
var selectedFields = [];

/*
  Fetches data from the given url and page.
*/
function fetchData(url, page, perPage) {
  return new Promise(function(resolve) {
    privateApiAjax({
      url: url + '&per_page=' + perPage + '&page=' + page,
      type: 'GET',
      success: function(data) {
        resolve(data);
      },
      error: function() {
        resolve(true);
      }
    });
  });
}

/*
  Fetches the assets fields data for the given field type and page.
  Default fields count will be less than 1000, so default fields are fetched in a single page.
  Type fields count can be more than 1000, so type fields are fetched in multiple pages.
  implemetation referenced from itil_asset_display_form_fields.js

  include_field_name query parameter is added for the API to return along with field name
*/
function fetchAssetFields(page, fieldType) {
  var url = API_V2_PATH + '/asset-type-fields?include_field_name=true&field_type=' + fieldType;
  var self = this;
  return new Promise(function(resolve) {
    self.fetchData(url, page, self.API_PER_PAGE).then(function(data) {
      
      self.assetFields = self.assetFields.concat(data.default_fields || data.type_fields);
      if ( fieldType === 'default_fields' ) {
        data.default_fields.forEach( function (field) {
          // Add the default field text as an array to the ancestry field.
          field.ancestry = [I18n.t("js_translations.default_field")];
        });
        resolve(true);
      } 
      if ( fieldType === 'type_fields' ) {
        if(page === INITIAL_PAGE && data.meta && data.meta.type_fields_count > data.type_fields.length) {
          // If the total type fields count is more than fetched type fields length, fetch the remaining pages.
          var totalPages = Math.ceil(data.meta.type_fields_count / self.API_PER_PAGE);
          var promises = [];
          // Fetch remaining pages from page 2 (already fetched first page)
          for (var page = INITIAL_PAGE + 1; page <= totalPages; page++) {
            promises.push(self.fetchAssetFields(page, fieldType));
          }
          Promise.all(promises).finally(function() {
            resolve(true);
          });
        } else {
          resolve(true);
        }
      } 
    });
  });
}

/*
  Fetches all the asset fields data for both default and type fields.
  Returns the cached asset fields data if already fetched.
*/
function fetchAllAssetFields() {
  if(this.assetFields.length) {
    return Promise.resolve(this.assetFields);
  }
  var self = this;
  var promises = ['default_fields', 'type_fields'].map(function(fieldType) {
    return self.fetchAssetFields(INITIAL_PAGE, fieldType);
  });
  return Promise.all(promises).then(function() { 
    return self.assetFields.map(function(asset) {
      asset.id = asset.name;
      if(asset.ancestry) {
        asset.ancestry = asset.ancestry.join(' > ');
      }
      return asset;
    })
  });
}

/*
  Fetches the fields data for the given fieldsFor.
*/
function fetchFieldsData(fieldsFor) {
  if (fieldsFor === this.MODULES.ASSETS) {
    return fetchAllAssetFields();
  }
}

/*
  Search the fields data based on the search term.
*/
function onQuery(fields, q) {
  var searchTerm = q.term,
      dropdownLimit = this.PLACEHOLDER_FIELDS_META.DROPDOWN_LIMIT,
      page = q.page || 1,
      data = fields.filter(this.onSearch.bind(this, searchTerm));
  q.callback({
      results: data.slice((page-1) * dropdownLimit, page * dropdownLimit),
      more: data.length >= page * dropdownLimit
  });
}

function onSearch(searchTerm, data) {
  if ( data.selected ) { return };
  searchTerm = searchTerm.trim().toLowerCase();
  return (
      data.label && data.label.toLowerCase().indexOf(searchTerm) > -1 ||
      (data.ancestry ? data.ancestry.toLowerCase().indexOf(searchTerm) > -1 : false)
  )
}

var self = this;

jQuery(document).ready(function(){

  var $fieldsSelectDropdown = jQuery('.table-placeholder .dropdown-menu');
  var $fieldsSearch = jQuery('.ph-fields-search');
  var $doneBtn = jQuery('.ph-fields-selector .btn-primary');

	// prevents the dropdown from closing when clicked inside
  $fieldsSelectDropdown.off().on('click', function(e) {
		e.stopPropagation();
	});

  // Opens the dropdown on click of the table placeholder button. 
  // Fetches the fields data and initializes the select2 dropdown (search).
	jQuery('.table-placeholder .fields-dropdown-toggle').off().on('click', function(e) {

		$fieldsSearch.select2({ multiple:true, data: [] });

    var fieldsFor = jQuery(this).data('fieldsfor');
    self.fetchFieldsData(fieldsFor).then(function(fields) {
			$fieldsSearch.select2({
				multiple: true,
				dropdownOffset: true,
				minimumInputLength: 3,
				minimumResultsForSearch: Infinity,
				data: fields,
				query: _.debounce(this.onQuery.bind(this, fields), 300),
				dropdownCssClass: 'fields-search-dropdown',
				formatInputTooShort: function (input, min) { return I18n.t("js_translations.enter_characters", {char_count: (min - input.length)}) },
				formatResult: function(data) {
						return (
								'<span class="field-name">' + data.label + '</span>' +
								'<div class="field-desc">' + data.ancestry + '</div>'
						);
				}
			})
		}, this);
    if(!self.selectedFields.length) {
      $doneBtn.prop('disabled', true);
    }
	});

	jQuery('.selected-fields').sortable();

  // On selecting a field, add the field to selectedFields and update the selected fields count.
  // Done button is enabled when atleast one field is selected.
	$fieldsSearch.off().on('select2-selecting', function(e) {
		e.preventDefault();
    e.object.selected = true
    self.selectedFields.push(e.object);
		$fieldsSearch.data().select2.close();
		jQuery('.selected-fields').append('<li data-field-name="' + e.object.name + '"> <i class="ficon-reorder1 fsize-14 mr8"></i> <span> ' + e.object.label + ' </span> <i class="ficon-close1 fsize-8 hide"></i> </li>');
    jQuery('.ph-fields-selector .selected-count .count').text(self.selectedFields.length);
    $doneBtn.prop('disabled', false);
    
    // Disable the search when the max fields are selected.
    if(self.selectedFields.length >= self.PLACEHOLDER_FIELDS_META.MAX_FIELDS) {
      $fieldsSearch.prop('disabled', true);
    }

    jQuery('.selected-fields li').off().on('mouseover', function() {
      jQuery(this).find('.ficon-close1').removeClass('hide');
    });

    jQuery('.selected-fields li').on('mouseout', function() {
      jQuery(this).find('.ficon-close1').addClass('hide');
    });

    // When the field is removed, remove the field from selectedFields and update the count.
    // Enable the search when at least one field is removed.
    jQuery('.selected-fields .ficon-close1').off().on('click', function() {
      var name = jQuery(this).parent().data('field-name');

      var field = self.selectedFields.find(function(f) {
        return f.name === name;
      });
      field.selected = false;
      self.selectedFields.splice(self.selectedFields.indexOf(field), 1);
      jQuery(this).parent().remove();
      jQuery('.ph-fields-selector .selected-count .count').text(self.selectedFields.length);
      $fieldsSearch.prop('disabled', false);

      // Done is disabled when no fields are selected.
      if(!self.selectedFields.length) {
        $doneBtn.prop('disabled', true);
      }
    });
	});

  // When Cancel is clicked, close the dropdown.
  jQuery('.ph-fields-selector .btn-secondary').off().on('click', function() {
    $fieldsSelectDropdown.hide();
    $fieldsSelectDropdown.parent().removeClass('open');
  });

  // When Done is clicked, update the input with the liquid code updated with selected fields.
  $doneBtn.off().on('click', function() {

    // The collection from which the fields are looked up.
    var collection = $doneBtn.data('collection');
    var headers = jQuery('.selected-fields li').map(function() { 
                    var li = jQuery(this);
                    return { 
                      name: li.data('field-name'), 
                      label: li.text().trim() 
                    } 
                  }).get();
    var liquid = '{% wordtable headers="' + JSON.stringify(headers) + '" collection="' + collection + '" %} {% endwordtable %}"}';

    // Set the liquid code to the active_email_body from  public/javascripts/placeholder-events.js 
    active_email_body.val(liquid);
    $fieldsSelectDropdown.hide();
    jQuery('.placeholder_close').trigger('click');
  });
  
})