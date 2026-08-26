function initSelect2Multiselect(select2) {
 if (select2) {
   /**
    * overwrite the findHighlightableChoices method to allow clicking on items that are already selected
    * in the original method, they don't filter out the results with '.select2-selected' class
    **/
   select2.findHighlightableChoices = function () {
     return this.results.find(
       ".select2-result-selectable:not(.select2-disabled)"
     );
   };

   /**
    * overwrite the onSelect method to handle the click events
    * uncheck selected option
    **/
   select2.onSelect = (function (origOnSelect) {
     // This function gets called when the options dropdown is clicked
     return function (data, options) {
       var target = options != null ? jQuery(options.target) : null;
       // If the click has happened outside the option items, return
       if (
         !target ||
         (!target.hasClass("select2-result") &&
           !target.parents().hasClass("select2-result"))
       ) {
         return;
       }

       // If the option item is clicked
       var selected = target.closest("li.select2-result");
       // if option is already selected, unselect it
       if (selected.hasClass("select2-selected")) {
         // remove it using the select2 unselect() method
         var toRemove = jQuery(
           ".select2-dropdown-open .select2-search-choice"
         ).filter(function (i, el) {
           return jQuery(el).data("select2-data").id == data.id;
         });
         select2.unselect(toRemove);
         // remove the select2-selected css class, as it's not removed automatically
         // (since normally the dropdown is closed and removed from the DOM at this point)
         selected.removeClass("select2-selected");
       } else {
         var selectedEl = target.closest("li.select2-result");
         var index = jQuery(selectedEl).index();
         // if option is not already selected, use the original onSelect method
         origOnSelect.apply(this, arguments);
         // Keep highlight on the clicked element as Select2 was trying to remove it and add it to the first element
         select2.removeHighlight();
         select2.highlight(index);
       }
     };
   })(select2.onSelect);
 }
}