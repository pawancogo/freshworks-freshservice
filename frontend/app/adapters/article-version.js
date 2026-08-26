import PathForProxyAdapter from "freshservice/Class/PathForProxyAdapter";

export default class ArticleVersionAdapter extends PathForProxyAdapter {

	namespace = 'solutions';

	urlForQuery(query) {
		return `${this.host}/solutions/articles/${query.adapterOptions.articleId}/versions`;
	}

	buildURL() {
		return super.buildURL(...arguments).replace('article-version', 'articles/version');
	}
}
