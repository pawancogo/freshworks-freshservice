import Component from '@ember/component';

export default Component.extend({

	actions: {
		getName(opt) {
			//Fetching the Name Value in compute action instead of computed property as its being called in each iterator
			//to provide names for all options in the select
			return opt.name ? opt.name : opt.__value__;
		},
    onselect(opt){
			this.select.actions.choose(opt);
		},
		mouseEnter(opt){
			this.select.actions.highlight(opt);
		}
	}
});
