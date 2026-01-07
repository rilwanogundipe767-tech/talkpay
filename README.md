
TalkPay is a decentralized on-chain therapy payment system built on the Stacks blockchain using Clarity smart contracts. It enables direct, secure fund transfers between clients and therapists for therapy sessions without intermediaries.

## Features

- **Session Registration**: Therapists can register sessions with clients, setting duration and pricing
- **Direct Payments**: Clients can pay for therapy sessions directly on-chain
- **Session Management**: Track session status, completion, and payment history
- **Refund Mechanism**: Handle cancellations and refunds when needed
- **Therapist Profiles**: Manage therapist availability, rates, and credentials
- **Client Records**: Maintain secure payment history for clients
- **Escrow System**: Hold funds securely until session completion
- **Session Verification**: Confirm session completion by both parties

## Smart Contract Functions

### Therapist Functions
- Register as a therapist with hourly rate
- Update availability status
- Create therapy sessions for clients
- Complete sessions and release funds
- Issue refunds for cancelled sessions

### Client Functions
- Pay for registered sessions
- Confirm session attendance
- Request refunds for cancelled sessions
- View payment history

### Administrative Functions
- Platform fee management
- Dispute resolution
- Emergency controls

## How It Works

1. **Therapist Registration**: Therapists register on-chain with their rate and credentials
2. **Session Creation**: Therapist creates a session booking for a specific client
3. **Payment Escrow**: Client pays for the session; funds held in escrow
4. **Session Completion**: Both parties confirm session completion
5. **Fund Release**: Upon confirmation, funds transfer to therapist minus platform fee

## Security Features

- Owner-only administrative functions
- Session state validation
- Double-confirmation for fund releases
- Secure escrow mechanism
- Refund protection

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
cd talkpay
clarinet check
```

### Testing

```bash
clarinet test
```

## Project Structure

```
talkpay/
├── contracts/
│   └── talkpay.clar
├── tests/
├── settings/
├── docs/
├── Clarinet.toml
├── package.json
└── README.md
```

## License

MIT

## Support

For issues and questions, please open an issue in the repository.
