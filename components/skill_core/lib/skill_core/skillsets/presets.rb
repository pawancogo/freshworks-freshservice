# frozen_string_literal: true

module SkillCore
  module Skillsets
    module Presets
      PRESETS = {
        it: [
          { id: 1, name: "Endpoint Support", description: "Device-level troubleshooting for laptops, desktops, and peripherals.", keywords: %w[laptop desktop printer hardware] },
          { id: 2, name: "Access Management", description: "User access provisioning, password resets, and permission changes.", keywords: %w[access permission login password] },
          { id: 3, name: "Network Support", description: "Connectivity, VPN, Wi-Fi, and LAN troubleshooting.", keywords: %w[vpn wifi network connectivity] },
          { id: 4, name: "Email & Collaboration", description: "Issues with email, calendar, Teams, Slack, or conferencing tools.", keywords: %w[outlook email teams calendar] },
          { id: 5, name: "Application Support", description: "Business application errors and performance issues.", keywords: %w[application error crash slow] },
          { id: 6, name: "Incident Management", description: "Major incidents, outages, and service disruptions.", keywords: %w[outage down incident critical] },
          { id: 7, name: "Change Management", description: "Change requests, approvals, and deployment coordination.", keywords: %w[change deployment release approval] },
          { id: 8, name: "Asset Management", description: "IT asset tracking, allocation, and inventory updates.", keywords: %w[asset inventory allocation device] },
          { id: 9, name: "Cloud & Infrastructure", description: "Cloud services, servers, and infrastructure operations.", keywords: %w[server aws azure cloud] },
          { id: 10, name: "Security Operations", description: "Security alerts, phishing, vulnerabilities, and compliance issues.", keywords: %w[phishing breach malware security] }
        ],
        hr: [
          { id: 1, name: "Employee Onboarding", description: "New hire documentation, setup, and orientation tasks.", keywords: ["onboarding", "new joiner", "induction", "documents"] },
          { id: 2, name: "Offboarding & Exit", description: "Exit formalities, clearances, and documentation.", keywords: %w[exit resignation clearance relieving] },
          { id: 3, name: "Payroll Support", description: "Salary issues, payslips, and compensation queries.", keywords: %w[salary payslip payroll deduction] },
          { id: 4, name: "Leave Management", description: "Leave requests, balances, and policy clarification.", keywords: ["leave", "vacation", "sick leave", "balance"] },
          { id: 5, name: "Benefits & Insurance", description: "Insurance enrollment and employee benefit queries.", keywords: %w[insurance benefits mediclaim coverage] },
          { id: 6, name: "Policy & Compliance", description: "HR policies, compliance concerns, and clarifications.", keywords: ["policy", "compliance", "code of conduct", "guideline"] },
          { id: 7, name: "Performance Management", description: "Appraisals, goals, and review cycle support.", keywords: %w[appraisal performance rating review] },
          { id: 8, name: "Employee Relations", description: "Workplace concerns, grievances, and mediation.", keywords: %w[grievance harassment complaint conflict] },
          { id: 9, name: "Training & Development", description: "Learning programs and skill development initiatives.", keywords: %w[training course certification workshop] },
          { id: 10, name: "HR Documentation", description: "Employment letters and official HR documents.", keywords: ["offer letter", "experience letter", "certificate", "letter"] }
        ],
        facilities: [
          { id: 1, name: "Workspace Access", description: "Access cards, biometric access, and visitor approvals.", keywords: ["access card", "badge", "entry", "visitor"] },
          { id: 2, name: "Maintenance Requests", description: "Repairs for electrical, plumbing, and infrastructure issues.", keywords: %w[repair plumbing electrical maintenance] },
          { id: 3, name: "HVAC & Utilities", description: "Air conditioning, lighting, and utility issues.", keywords: ["ac", "air conditioning", "lighting", "power"] },
          { id: 4, name: "Cleaning & Housekeeping", description: "Cleaning service requests and hygiene concerns.", keywords: %w[cleaning housekeeping hygiene washroom] },
          { id: 5, name: "Seating & Workspace Allocation", description: "Desk allocation and workspace rearrangement.", keywords: %w[desk seating cubicle allocation] },
          { id: 6, name: "Equipment & Supplies", description: "Office supplies and facility equipment requests.", keywords: %w[chair table supplies equipment] },
          { id: 7, name: "Event Setup", description: "Meeting room setup and event arrangements.", keywords: ["meeting room", "projector", "setup", "event"] },
          { id: 8, name: "Parking Management", description: "Parking allocation and vehicle access issues.", keywords: %w[parking vehicle slot pass] },
          { id: 9, name: "Safety & Compliance", description: "Fire safety and compliance concerns.", keywords: ["fire safety", "compliance", "hazard", "emergency"] },
          { id: 10, name: "Vendor Coordination", description: "Vendor service and facility partner coordination.", keywords: ["vendor", "contractor", "service provider", "escalation"] }
        ],
        finance: [
          { id: 1, name: "Accounts Payable", description: "Invoice processing and vendor payments.", keywords: %w[invoice payment vendor bill] },
          { id: 2, name: "Accounts Receivable", description: "Customer billing and collections.", keywords: %w[receivable collection billing outstanding] },
          { id: 3, name: "Payroll Finance", description: "Payroll processing and reimbursements.", keywords: %w[payroll reimbursement expense claim] },
          { id: 4, name: "Taxation", description: "Tax filing, GST, and compliance matters.", keywords: %w[gst tax filing compliance] },
          { id: 5, name: "Budget & Forecasting", description: "Budget approvals and financial planning.", keywords: %w[budget forecast planning approval] },
          { id: 6, name: "Procurement Finance", description: "Purchase order and financial approvals.", keywords: ["po", "purchase order", "approval", "procurement"] },
          { id: 7, name: "Audit & Compliance", description: "Financial audits and regulatory requirements.", keywords: %w[audit compliance regulation documentation] },
          { id: 8, name: "Refunds & Adjustments", description: "Refund processing and financial corrections.", keywords: %w[refund adjustment reversal credit] },
          { id: 9, name: "Expense Management", description: "Travel and expense claim processing.", keywords: %w[expense travel claim receipt] },
          { id: 10, name: "Financial Reporting", description: "Financial statements and management reports.", keywords: ["report", "statement", "balance sheet", "pnl"] }
        ],
        legal: [
          { id: 1, name: "Contract Drafting", description: "Drafting new agreements and legal documents.", keywords: %w[contract agreement draft clause] },
          { id: 2, name: "Contract Review", description: "Reviewing and approving legal contracts.", keywords: %w[review legal clause approval] },
          { id: 3, name: "NDA & Confidentiality", description: "NDA creation and confidentiality agreements.", keywords: ["nda", "confidentiality", "non disclosure", "agreement"] },
          { id: 4, name: "Compliance & Regulatory", description: "Legal compliance and regulatory queries.", keywords: %w[compliance regulation policy legal] },
          { id: 5, name: "Litigation Support", description: "Legal disputes and case management.", keywords: %w[litigation dispute case notice] },
          { id: 6, name: "IP Management", description: "Trademark, patent, and intellectual property matters.", keywords: %w[trademark patent ip copyright] },
          { id: 7, name: "Vendor Agreements", description: "Vendor contract drafting and review.", keywords: %w[vendor agreement msa contract] },
          { id: 8, name: "Employment Law", description: "Employment contracts and labor law matters.", keywords: ["employment", "labor law", "contract", "policy"] },
          { id: 9, name: "Legal Advisory", description: "General legal consultation and advisory support.", keywords: ["advisory", "legal opinion", "consultation", "guidance"] },
          { id: 10, name: "Policy Drafting", description: "Drafting and updating company policies.", keywords: %w[policy guideline draft governance] }
        ]
      }.deep_freeze

      class << self
        def presets_for(workspace)
          key = preset_key(workspace)&.to_sym
          PRESETS[key] || []
        end

        private

        def preset_key(workspace)
          workspace.preferences&.dig('business_function') || Workspace::Constants::TEMPLATE_TYPE_BY_ID[workspace.template_type]
        end
      end
    end
  end
end
