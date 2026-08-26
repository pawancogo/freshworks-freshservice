import Component from '@ember/component';
import { inject as service } from '@ember/service';
import { CURRENCYFREEZESTATUS, CONTINENT_BY_CURRENCY_CODE, CURRENCY_CODE } from 'freshservice/constants/purchase-orders/new';
import { get, computed, set, setProperties } from '@ember/object';
import { alias, reads, equal } from '@ember/object/computed';

export default Component.extend({
	store: service(),
	currentAccount: service(),
	previousCurrency: null,
	previousConversionRate: null,
	currencyFormScope: null,
	poModel: alias('object'),
	helpdeskCurrency: reads('currentAccount.currencySymbol'),
	isEuroSelected: equal('poModel.poCurrency.id', CURRENCY_CODE.EURO),
	showConversionRate: computed('poModel.poCurrency', function () {
		return (get(this, 'poModel.poCurrency.symbol') === get(this, 'helpdeskCurrency')) ? false : true;
	}),
	currencyFormatList: computed('poModel.poConversionRate', function () {
		return this.store.query('currency-format', {
			continent: CONTINENT_BY_CURRENCY_CODE[get(this, 'poModel.poCurrency.id')]
		});
	}),

	disableCurrencyField: computed('object.status', function () {
		let poStatus = get(this, 'object.status');
		return (CURRENCYFREEZESTATUS.includes(poStatus)) ? true : false;
	}),

	currencyList: computed(function () {
		return get(this, 'store').findAll('currency');
	}),
	init() {
		setProperties(this, {
			'currencyFormScope': get(this, 'fs'),
			'poModel.poCurrencyId': get(this, 'poModel.poCurrency.id')
		});
		this.copyPreviousCurrency();
		this._super(...arguments);
	},
    copyPreviousCurrency() {
		this.currencyList.then((currencyList) => {
			const selectedCurrency = currencyList.find(currency => get(currency, 'id') === get(this, 'poModel.poCurrency.id'));
			setProperties(this, {
				'previousCurrency': selectedCurrency,
				'previousConversionRate': get(this, 'poModel.poConversionRate'),
				'previousCountry': get(this, 'poModel.currencyCountry'),
				'previousCurrencySeparator': get(this, 'poModel.currencySeparator'),
			});
		});
	},
	setNewCurrency() {
		this.copyPreviousCurrency();
		set(this, 'poModel.poCurrency', this.currencyList.find(currency => currency.id === get(this, 'poModel.poCurrencyId')));
		set(this, 'poModel.poConversionRate', get(this, 'poModel.poCurrency.conversionRate'));
	},
	actions: {
		//TODO: Revisit this file to check for optimization especially in actions.
		onCurrencyChange: function () {
			const purchaseItems = get(this, 'poModel.purchaseItems');
			if ( (purchaseItems.length == 1 && purchaseItems.firstObject.item_name) || purchaseItems.length > 1 ) {
				set(this, 'resetPurchaseItemsCostTrigger', true);
			} else {
				this.setNewCurrency();
				set(this, 'poModel.currencyCountry', null);
				set(this, 'poModel.currencySeparator', null);
			}
		},
		cancelChange: function () {
			setProperties(this, {
				'poModel.poCurrency': get(this, 'previousCurrency'),
				'poModel.poCurrencyId': get(this, 'previousCurrency.id'),
				'poModel.poConversionRate': get(this, 'previousConversionRate'),
				'poModel.currencyCountry': get(this, 'previousCountry'),
				'poModel.currencySeparator': get(this, 'previousCurrencySeparator'),
			});
		},

		resetPurchaseDetailsCost: function () {
			this.setNewCurrency();
			let purchaseItems = get(this, 'poModel.purchaseItems');
			let poAll = []
			purchaseItems.forEach(item => {
				let poItem = {}
				poItem.item_type = get(item, 'item_type')
				poItem.item_name = get(item, 'item_name')
				poItem.description = get(item, 'description')
				poItem.cost = 0;
				poItem.quantity = get(item, 'quantity');
				poItem.tax_percentage = get(item, 'tax_percentage') || 0;
				poAll.push(poItem);
			})
			setProperties(this, {
				'poModel.purchaseItems': poAll,
				'resetPurchaseItemsCostTrigger': false,
				'poModel.currencyCountry': null,
				'poModel.currencySeparator': null
			});
		},
		onCountrySelected(model, property, value) {
			const currencyFormat = this.currencyFormatList.find(currencyFormat => {
                return currencyFormat.countryName === value;
			});
			set(this, 'poModel.currencySeparator', currencyFormat.currencySeparator);
		}
	}
});
