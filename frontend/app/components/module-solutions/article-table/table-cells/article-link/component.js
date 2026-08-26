import Component from '@glimmer/component';
import { A } from '@ember/array';
import { FREDDY_GENERATED_SOURCE } from 'freshservice/constants/solutions/article-generation';

export default class ArticleLink extends Component {

	get row() {
		return this.args.row;
	}

	get column() {
		return this.args.column;
	}

	get isExternalArticle() {
		return !this.isFolder && (this.row.url !== null);
	}

	get showWithFreddyIcon(){
		return this.row.source === FREDDY_GENERATED_SOURCE;
	}

	get isFolder() {
		return this.row.constructor?.modelName === 'folder';
	}

	get routeName() {
		return this.isFolder ? 'solutions.index.categories.folders' : 'solutions.articles.show';
	}

	get routeModels() {
		return this.isFolder ? A([this.row.categoryId.toString(), this.row.id.toString()]) : this.row.id;
	}

	get iconName() {
		return this.isFolder ? 'folder-blue' : 'all-articles';
	}
}
