var workflowReorderUtils = function (positionData, workflowsLength, options) {
  var positionData = positionData;
  var options = options;
  var reorderForm = jQuery("#sort-workflows ul"), reoderedItems = [];

  var updatePosition = function (elements, reset) {
    if (reset) {
      var el, position, forceReset = false;
      jQuery.each(elements, function (index, item) {
        el = jQuery(this);
        position = el.attr('data-original-position');
        if (position != positionData[index].id) {
          forceReset = true;
        }
        el.attr('data-position', position)
          .find('[name="position"]')
          .val(position)
          .trigger('change', true);
      });
      // case: reorder by input position change without any drag reorder event
      // required to reset list elements position until drag reorder happen
      if (forceReset) {
        elements.sort(function (a, b) {
          var aPosition = parseInt(a.getAttribute('data-original-position')),
            bPosition = parseInt(b.getAttribute('data-original-position'));
          if (aPosition > bPosition) return 1;
          if (aPosition < bPosition) return -1;
          return 0;
        });
        elements.detach().appendTo(reorderForm);
      }
    } else {
      var position;
      jQuery.each(elements, function (index, item) {
        position = positionData[index].id;
        jQuery(this)
          .attr('data-position', position)
          .find('[name="position"]')
          .val(position)
          .trigger('change', true);
      });
    }
  };

  var getItemsPosition = function () {
    var position_hash = $H();
    var item_id;
    jQuery.each(jQuery("#sort-workflows ul li"), function (index, item) {
      item_id = item.getAttribute("item_id");
      position_hash.set(item_id, index + 1);
    });
    return position_hash.fs_toJSON();
  }

  var initialItemsPosition = getItemsPosition();

  reorderForm.sortable({
    containment: "parent",
    tolerance: "pointer",
    items: "li",
    update: function (e, ui) {
      updatePosition(jQuery(ui.item).closest('.sort-list').find('li'));
      ui.item.effect("highlight", { color: "#F5F7F9" }, 2000);
    }
  }).parents("form").submit(function (ev) {
    this['reorderlist'].value = getItemsPosition();
    this['reorderedItems'].value = _.uniq(reoderedItems);
    this['initialItemsPosition'].value = initialItemsPosition;
  });

  reorderForm.on("sortstop", function (event, ui) {
    reoderedItems.push(ui.item.attr('item_id'));
  });

  jQuery("#workflow-reorder-save").click(function (ev) {
    if (options && options.saveCallback) {
      options.saveCallback(getItemsPosition());
    }
    else {
      jQuery("#sort-workflows form").submit();
    }
  });

  jQuery('[name="position"]').change(function (e, ignore) {
    if (ignore) return;
    var currentEl = jQuery(this).closest('li');
    var targetEl = currentEl.siblings('[data-position="' + this.value + '"]');
    if (parseInt(currentEl.attr('data-position')) >= parseInt(this.value)) {
      targetEl.before(currentEl);
    } else {
      targetEl.after(currentEl);
    }
    reorderForm.sortable('refresh');
    currentEl.effect("highlight", { color: "#F5F7F9" }, 2000);
    updatePosition(currentEl.closest('.sort-list').find('li'));
  });

  jQuery('[name="position"]').on('focus', function (e) {
    var el = jQuery(this);
    jQuery('[name="position"].select2-offscreen:not([value="' + e.target.value + '"])').select2('destroy');
    if (!el.hasClass('select2-offscreen')) {
      el.select2({
        data: positionData,
        dropdownCssClass: 'wf-position-dropdown',
        minimumResultsForSearch: 1,
        dropdownOffset: true
      }).select2('open');
    }
  });

  if (workflowsLength > 1) {
    jQuery('#workflow-reorder-save').removeClass('disabled');
  }
}