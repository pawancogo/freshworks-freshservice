export default class SearchInSection {
	/**
		Filters the input collection based on the search term.
		@param {object} collection
			@Example
			[{
				section: 'Common Layout',
				entries: [{
					name: 'Custom Stylesheet'
				}, {
					name: 'Head'
				}, {
					name: 'Header'
				}, {
					name: 'Footer'
				}, {
					name: 'Page Layout'
				}]
			},
			{
				section: 'Home and Login',
				entries: [{
					name: 'Home'
				}, {
					name: 'Signup'
				}, {
					name: 'Login'
				}]
			}]
		@param {string} searchTerm
			@example: 'head'

		*/

	constructor(args) {
		this.collection = args.collection;
		this.searchTerm = args.searchTerm;
	}
	/**
		@function filteredCollection
		@when searchTerm: 'he'
		@Output
		[{
			section: 'common_layout',
			entries: [{
				name: 'Custom Stylesheet'
			}, {
				name: 'Head'
			}, {
				name: 'Header'
			}]
		}]
	*/
	filteredCollection() {
		if (!this.searchTerm.length) return this.collection;
		let filteredCollection = [];
		/* eslint-disable no-unused-vars */
		for (let section of this.collection) {
			let filtered_entries = section.entries.filter(value => (value['name']).toLowerCase().includes(this.searchTerm.toLowerCase()));
			if (filtered_entries.length) filteredCollection.push({...section,
				entries: filtered_entries
			});
		}
		return filteredCollection;
	}
}
