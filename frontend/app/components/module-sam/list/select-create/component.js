import Component from '@ember/component';

export default Component.extend({
	category:null,
	actions: {
		fetchOptions(searchTerm) {
			this.set('options', []);
			this.get('fetchCategoryOptions')(searchTerm);
		},
		onCreate(){
    },
		onCategoryChange(selected){
			if(selected){
				this.set('category', selected.toJSON());
				this.get('onCategoryChange')(selected);
			}else{
				this.get('onCategoryChange')(null);
				this.set('category', null);
			}
		}
	},
	init: function() {
		this.get('onCategoryDdInit')();
		this._super(...arguments);
	}
});
