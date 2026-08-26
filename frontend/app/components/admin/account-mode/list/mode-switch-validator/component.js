import Component from "@glimmer/component";

export default class ModeSwitchValidator extends Component {
  KBLinks = {
    esm: 'https://support.freshservice.com/en/support/solutions/articles/50000012089-switch-to-employee-support-mode',
    msp: 'https://support.freshservice.com/en/support/solutions/articles/50000012090-switch-to-managed-services-mode'
  };

  config = {
    pro: {
      toMsp: {
        sections: [
          {
            title: 'fs.account_mode.msp.switch_to_mode.prevalidation.section1.title',
            class: 'mb24',
            items: [
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line1" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line2" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line3" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line4" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line5" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line6" },
              {
                class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line7",
                items: [
                  { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line8" },
                  { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line9" },
                  { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line10" },
                  { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line11" },
                  { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line12" }
                ]
              },
              { class: 'p4 flex f-align-center', key: 'fs.account_mode.msp.switch_to_mode.prevalidation.section1.nav_link', href: this.KBLinks.msp }
            ]
          },
          {
            title: 'fs.account_mode.msp.switch_to_mode.prevalidation.section2.title',
            class: 'mb24',
            items: [
              { class: 'ml18 p4', key: 'fs.account_mode.msp.switch_to_mode.prevalidation.section2.line1' },
              { class: 'ml18 p4', key: 'fs.account_mode.msp.switch_to_mode.prevalidation.section2.line2' }
            ]
          }
        ]
      },
      toEsm: {
        sections: [
          {
            title: 'fs.account_mode.esm.switch_to_mode.prevalidation.section1.title',
            class: '',
            items: [
              { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line1" },
              { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line2" },
              { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line3" },
              { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line4" },
              { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line5" },
              {
                class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line6",
                items:[
                  { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line8" },
                  { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line7" },
                ]
              },
              {
                class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line9",
                items: [
                  { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line10" },
                  { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line11" },
                  { class: "ml18 p4", key: "fs.account_mode.esm.switch_to_mode.prevalidation.section1.line12" },
                ]
              },
              { class: 'p4 flex f-align-center', key: 'fs.account_mode.msp.switch_to_mode.prevalidation.section1.nav_link', href: this.KBLinks.esm }
            ]
          }
        ]
      }
    },
    low: {
      toMsp: {
        sections: [
          {
            title: 'fs.account_mode.msp.switch_to_mode.prevalidation.section1.title',
            class: 'mb24',
            items: [
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line1" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line2" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line3" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line4" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line13" },
              { class: "ml18 p4", key: "fs.account_mode.msp.switch_to_mode.prevalidation.section1.line5" }
            ]
          },
        ]
      },
      toEsm: {
        sections: [
          {
            title: 'fs.account_mode.esm.switch_to_mode.prevalidation.section1.title',
            class: 'mb24',
            items: [
              { class: "ml18 mb8 p4", key: "fs.account_mode.esm.switch_to_mode.changes.change1" },
              { class: "ml18 mb8 p4", key: "fs.account_mode.esm.switch_to_mode.changes.change2" },
              { class: "ml18 mb8 p4", key: "fs.account_mode.esm.switch_to_mode.changes.change3" },
              { class: "ml18 mb8 p4", key: "fs.account_mode.esm.switch_to_mode.changes.change4" },
              { class: "ml18 mb8 p4", key: "fs.account_mode.esm.switch_to_mode.changes.change5" },
              { class: "ml18 mb8 p4", key: "fs.account_mode.esm.switch_to_mode.changes.change6" }
            ]
          },
        ]
      }
    }
  }

  get planConfig() {
    if (this.args.multiPortalEnabled) {
      return this.config.pro;
    }
    return this.config.low;
  }
}