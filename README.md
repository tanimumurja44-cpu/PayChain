
PayChain is a decentralized payroll management system built on the Stacks blockchain using Clarity smart contracts. It provides transparent, verifiable, and automated salary management for organizations, ensuring trust and accountability in employee compensation.

## Features

### Core Functionality
- **Employee Registration**: Register employees with their wallet addresses and position details
- **Salary Management**: Set and update employee salaries with proper authorization
- **Payment Processing**: Process monthly salary payments with verification
- **Payment History**: Track all payment transactions for transparency
- **Organization Management**: Multi-organization support with admin controls
- **Access Control**: Role-based permissions for HR and admin functions

### Key Benefits
- **Transparency**: All salary and payment data is verifiable on-chain
- **Automation**: Automated payment processing with built-in safety checks
- **Security**: Cryptographic verification of all transactions
- **Compliance**: Immutable audit trail for regulatory requirements
- **Cost Efficiency**: Reduced administrative overhead

## Smart Contract Architecture

The PayChain system consists of a single main contract (`payroll-manager.clar`) that handles:

1. **Employee Management**
   - Registration and profile updates
   - Role assignments and permissions
   - Employee status tracking

2. **Salary Administration**
   - Salary setting and modifications
   - Bonus and adjustment handling
   - Payment scheduling

3. **Payment Processing**
   - Monthly salary disbursements
   - Payment verification and logging
   - Balance and escrow management

4. **Organization Control**
   - Multi-tenant organization support
   - Admin and HR role management
   - Company-wide policy enforcement

## Data Structures

### Employee Profile
```clarity
{
  employee-address: principal,
  organization-id: uint,
  position: (string-ascii 50),
  monthly-salary: uint,
  start-date: uint,
  is-active: bool,
  total-paid: uint,
  last-payment-block: uint
}
```

### Payment Record
```clarity
{
  employee: principal,
  amount: uint,
  payment-date: uint,
  block-height: uint,
  payment-type: (string-ascii 20)
}
```

### Organization
```clarity
{
  name: (string-ascii 100),
  admin: principal,
  total-employees: uint,
  total-payroll: uint,
  is-active: bool
}
```

## Usage Examples

### Register Employee
```clarity
(contract-call? .payroll-manager register-employee 
  'SP1EMPLOYEE123... 
  u1 
  "Software Engineer" 
  u5000000000)  ;; 5000 STX monthly
```

### Process Monthly Payment
```clarity
(contract-call? .payroll-manager process-payment 'SP1EMPLOYEE123...)
```

### Update Salary
```clarity
(contract-call? .payroll-manager update-salary 'SP1EMPLOYEE123... u6000000000)
```

## Security Features

- **Access Control**: Only authorized admins and HR personnel can manage employees
- **Payment Verification**: Multiple checks prevent duplicate or invalid payments
- **Organization Isolation**: Employees can only be managed within their organization
- **Reentrancy Protection**: Guards against malicious contract interactions
- **Input Validation**: Comprehensive validation of all function parameters

## Testing

Run the test suite using:
```bash
clarinet test
```

## Deployment

1. Check contract syntax:
   ```bash
   clarinet check
   ```

2. Deploy to testnet:
   ```bash
   clarinet deploy --testnet
   ```

3. Deploy to mainnet:
   ```bash
   clarinet deploy --mainnet
   ```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions, please open an issue on the GitHub repository.

---

Built with ❤️ on Stacks blockchain