import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';

export default class ModulePrintCmdbComponent extends Component {
  @service store;
  @service currentAccount;

  @tracked inventory = [];
  @tracked software = [];
  @tracked businessServices = [];
  @tracked isLoaded = false;

  sectionsConfig = [
    {
      key: 'inventory',
      dataKey: 'inventory',
      apiType: 'cis',
      isVisible: () => this.currentAccount.isHamEnabled,
      titleKey: 'fs.d42.associations-panel.section.inventory',
      testId: 'cmdb-inventory-section',
      fields: [
        { label: null, value: 'item_name', bold: true },
        { labelKey: 'fs.common.category', value: 'category', bold: true },
        { labelKey: 'fs.tickets.assets.used_by', value: 'item_user_name', bold: true, useHelper: 'add-default-double-dash' }
      ],
      showFor: ['ticket', 'change']
    },
    {
      key: 'software',
      dataKey: 'software',
      apiType: 'softwares',
      isVisible: () => this.currentAccount.isSamEnabled,
      titleKey: 'fs.applications.list.software',
      testId: 'cmdb-software-section',
      fields: [
        { label: null, value: 'item_name', bold: true },
        { labelKey: 'fs.common.managed_by', value: 'item_agent_name', bold: true, useHelper: 'add-default-double-dash' },
        { labelKey: 'fs.common.managed_by_group', value: 'item_group_name', bold: true, useHelper: 'add-default-double-dash' }
      ],
      showFor: ['ticket']
    },
    {
      key: 'businessServices',
      dataKey: 'businessServices',
      apiType: 'services',
      isVisible: () => this.currentAccount.isHamEnabled,
      titleKey: 'fs.d42.associate_ci.category_dropdown.services',
      testId: 'cmdb-business-services-section',
      fields: [
        { label: null, value: 'item_name', bold: true },
        { labelKey: 'fs.tickets.assets.used_by', value: 'item_user_name', bold: true, useHelper: 'add-default-double-dash' }
      ],
      showFor: ['ticket', 'change']
    }
  ];

  constructor() {
    super(...arguments);
    this.loadAllCmdbAssets.perform();
  }

  isSectionVisible(section) {
    return section.isVisible ? section.isVisible() : true;
  }

  isSectionAllowedForModel(section, modelName) {
    return !modelName || section.showFor.includes(modelName);
  }


  get visibleSections() {
    const modelName = this.args.model?.constructor?.modelName;
    return this.sectionsConfig.filter((section) => {
      const hasData = this[section.dataKey]?.length > 0;
      const isAllowed = this.isSectionAllowedForModel(section, modelName);
      const isSectionVisible = this.isSectionVisible(section);
      return hasData && isAllowed && isSectionVisible;
    });
  }


  @(task(function* () {
    const model = this.args.model;
    if (!model || !model.id) {
      this.isLoaded = true;
      return;
    }

    const modelName = model.constructor.modelName;

    for (const section of this.sectionsConfig) {
      const isAllowed = this.isSectionAllowedForModel(section, modelName);
      const isSectionVisible = this.isSectionVisible(section);

      if (isAllowed && isSectionVisible) {
        this[section.dataKey] = yield model.fetchAssociatedCisByType(section.apiType);
      } else {
        this[section.dataKey] = [];
      }
    }

    this.isLoaded = true;
    if (typeof this.args.setDependencyAsLoaded === 'function') {
      this.args.setDependencyAsLoaded('cmdb');
    }
  }).drop()) loadAllCmdbAssets;
}
