import Component from '@ember/component';
import { computed } from '@ember/object';

export default Component.extend({
	searchTerm:null,
	classNames: ['ember-power-select-search'],
	onCreate() {},

  click(/*event*/) {
    //this.fetchOptions();
	},
	isVisibleAdd: computed('options', function() {
		if(this.searchTerm){
			return this.options.filterBy('name', this.searchTerm).length == 0? this.searchTerm.length>0 ? true: false :false;
		}else{
			return false;
		}

  }),
  actions: {
    oninput(searchTerm) {
			this.set('searchTerm',searchTerm);
			this.fetchOptions(searchTerm);
    },
    onselect(){
      this.set('tempCategoryOption.name',this.get('searchTerm'));
      this.select.actions.choose(this.tempCategoryOption);
    }
	},
	init:function(){
    this._super(...arguments);
  },

});
