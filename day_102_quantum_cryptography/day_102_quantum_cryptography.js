'use strict';

/*
 * Quantum Cryptography: Event-Driven BB84 Protocol Engine
 *
 * Implements:
 * - BB84 state preparation and measurement simulation
 * - Independent basis selection
 * - Intercept-resend attacks
 * - Channel noise
 * - Basis reconciliation
 * - QBER evaluation
 * - Security policy evaluation
 * - Asynchronous experiment execution
 * - Event-driven audit records
 * - Statistical attack detection
 *
 * Runtime: Node.js 18+
 * No external dependencies.
 *
 * This is a classical educational simulation.
 * It is not a production quantum cryptography implementation.
 */

const crypto = require('node:crypto');
const { EventEmitter } = require('node:events');
const fs = require('node:fs/promises');
const path = require('node:path');

const SessionState = Object.freeze({
    CREATED: 'CREATED',
    TRANSMITTING: 'TRANSMITTING',
    SIFTING: 'SIFTING',
    VERIFYING: 'VERIFYING',
    ACCEPTED: 'ACCEPTED',
    ABORTED: 'ABORTED',
    FAILED: 'FAILED'
});

const Basis = Object.freeze({
    RECTILINEAR: 'RECTILINEAR',
    DIAGONAL: 'DIAGONAL'
});

class ValidationError extends Error {
    constructor(message) {
        super(message);
        this.name = 'ValidationError';
    }
}

class ProtocolError extends Error {
    constructor(message) {
        super(message);
        this.name = 'ProtocolError';
    }
}

class RandomSource {
    bit() {
        return crypto.randomInt(0, 2);
    }

    basis() {
        return this.bit() === 0
            ? Basis.RECTILINEAR
            : Basis.DIAGONAL;
    }

    probability(p) {
        return crypto.randomInt(0, 1_000_000) / 1_000_000 < p;
    }

    index(maximum) {
        return crypto.randomInt(0, maximum);
    }

    shuffle(items) {
        const result = [...items];

        for (let i = result.length - 1; i > 0; i--) {
            const j = this.index(i + 1);
            [result[i], result[j]] = [result[j], result[i]];
        }

        return result;
    }
}

class SecurityPolicy {
    constructor({
        qberThreshold = 0.11,
        minimumSampleSize = 20,
        minimumRemainingBits = 10,
        requireAuthenticatedChannel = true
    } = {}) {
        this.qberThreshold = qberThreshold;
        this.minimumSampleSize = minimumSampleSize;
        this.minimumRemainingBits = minimumRemainingBits;
        this.requireAuthenticatedChannel = requireAuthenticatedChannel;

        this.validate();
    }

    validate() {
        if (
            !Number.isFinite(this.qberThreshold) ||
            this.qberThreshold < 0 ||
            this.qberThreshold > 1
        ) {
            throw new ValidationError('Invalid QBER threshold.');
        }

        if (
            !Number.isInteger(this.minimumSampleSize) ||
            this.minimumSampleSize < 10
        ) {
            throw new ValidationError('Minimum sample size must be at least 10.');
        }

        if (
            !Number.isInteger(this.minimumRemainingBits) ||
            this.minimumRemainingBits < 1
        ) {
            throw new ValidationError('Minimum remaining bits must be positive.');
        }
    }

    evaluate({ qber, sampleSize, remainingBits, authenticated }) {
        const failures = [];

        if (sampleSize < this.minimumSampleSize) {
            failures.push('INSUFFICIENT_VERIFICATION_SAMPLE');
        }

        if (remainingBits < this.minimumRemainingBits) {
            failures.push('INSUFFICIENT_REMAINING_BITS');
        }

        if (qber > this.qberThreshold) {
            failures.push('QBER_THRESHOLD_EXCEEDED');
        }

        if (this.requireAuthenticatedChannel && !authenticated) {
            failures.push('UNAUTHENTICATED_CLASSICAL_CHANNEL');
        }

        return Object.freeze({
            eligible: failures.length === 0,
            failures: Object.freeze(failures)
        });
    }
}

class BB84Session extends EventEmitter {
    #config;
    #random;
    #state = SessionState.CREATED;
    #records = [];
    #sifted = [];
    #verification = [];
    #remainingBits = [];
    #audit = [];

    constructor({
        transmissionCount = 2048,
        channelNoise = 0.01,
        eveProbability = 0,
        sampleFraction = 0.20,
        authenticated = true,
        policy = new SecurityPolicy()
    } = {}) {
        super();

        this.#validateConfig({
            transmissionCount,
            channelNoise,
            eveProbability,
            sampleFraction
        });

        this.id = crypto.randomUUID();

        this.#config = Object.freeze({
            transmissionCount,
            channelNoise,
            eveProbability,
            sampleFraction,
            authenticated
        });

        this.#random = new RandomSource();
        this.policy = policy;
    }

    get state() {
        return this.#state;
    }

    get auditTrail() {
        return Object.freeze([...this.#audit]);
    }

    #validateConfig(config) {
        const {
            transmissionCount,
            channelNoise,
            eveProbability,
            sampleFraction
        } = config;

        if (
            !Number.isSafeInteger(transmissionCount) ||
            transmissionCount < 100 ||
            transmissionCount > 1_000_000
        ) {
            throw new ValidationError('Transmission count must be 100 to 1,000,000.');
        }

        for (const [name, value] of Object.entries({
            channelNoise,
            eveProbability,
            sampleFraction
        })) {
            if (!Number.isFinite(value) || value < 0 || value > 1) {
                throw new ValidationError(`${name} must be between 0 and 1.`);
            }
        }

        if (sampleFraction === 0) {
            throw new ValidationError('Sample fraction cannot be zero.');
        }
    }

    #transition(next) {
        const allowed = {
            [SessionState.CREATED]: [SessionState.TRANSMITTING],
            [SessionState.TRANSMITTING]: [SessionState.SIFTING],
            [SessionState.SIFTING]: [SessionState.VERIFYING],
            [SessionState.VERIFYING]: [
                SessionState.ACCEPTED,
                SessionState.ABORTED
            ]
        };

        if (!allowed[this.#state]?.includes(next)) {
            throw new ProtocolError(
                `Invalid transition: ${this.#state} -> ${next}`
            );
        }

        const previous = this.#state;
        this.#state = next;

        this.#record('STATE_TRANSITION', { previous, next });
    }

    #record(event, details = {}) {
        const entry = Object.freeze({
            timestamp: new Date().toISOString(),
            sessionId: this.id,
            event,
            details: Object.freeze({ ...details })
        });

        this.#audit.push(entry);
        this.emit('audit', entry);
    }

    #measure(bit, preparedBasis, measurementBasis) {
        if (preparedBasis === measurementBasis) {
            return bit;
        }

        return this.#random.bit();
    }

    #transmit() {
        this.#transition(SessionState.TRANSMITTING);

        const {
            transmissionCount,
            channelNoise,
            eveProbability
        } = this.#config;

        for (let index = 0; index < transmissionCount; index++) {
            const senderBit = this.#random.bit();
            const senderBasis = this.#random.basis();
            const receiverBasis = this.#random.basis();

            let transmittedBit = senderBit;
            let transmittedBasis = senderBasis;
            let intercepted = false;

            if (this.#random.probability(eveProbability)) {
                intercepted = true;

                const eveBasis = this.#random.basis();

                transmittedBit = this.#measure(
                    senderBit,
                    senderBasis,
                    eveBasis
                );

                transmittedBasis = eveBasis;
            }

            let receiverBit = this.#measure(
                transmittedBit,
                transmittedBasis,
                receiverBasis
            );

            if (this.#random.probability(channelNoise)) {
                receiverBit ^= 1;
            }

            this.#records.push({
                index,
                senderBit,
                senderBasis,
                receiverBasis,
                receiverBit,
                intercepted
            });
        }

        this.#record('TRANSMISSION_COMPLETED', {
            count: this.#records.length,
            intercepted: this.#records.filter(r => r.intercepted).length
        });
    }

    #sift() {
        this.#transition(SessionState.SIFTING);

        this.#sifted = this.#records.filter(
            record => record.senderBasis === record.receiverBasis
        );

        const required = (
            this.policy.minimumSampleSize +
            this.policy.minimumRemainingBits
        );

        if (this.#sifted.length <= required) {
            throw new ProtocolError('Insufficient sifted bits.');
        }

        this.#record('BASIS_RECONCILIATION_COMPLETED', {
            transmitted: this.#records.length,
            retained: this.#sifted.length,
            discarded: this.#records.length - this.#sifted.length
        });
    }

    #verify() {
        this.#transition(SessionState.VERIFYING);

        const sampleSize = Math.max(
            this.policy.minimumSampleSize,
            Math.ceil(
                this.#sifted.length * this.#config.sampleFraction
            )
        );

        if (sampleSize >= this.#sifted.length) {
            throw new ProtocolError('No undisclosed bits remain.');
        }

        const selected = new Set();

        while (selected.size < sampleSize) {
            selected.add(this.#random.index(this.#sifted.length));
        }

        const sample = [];
        const remaining = [];

        this.#sifted.forEach((record, index) => {
            if (selected.has(index)) {
                sample.push(record);
            } else {
                remaining.push(record.receiverBit);
            }
        });

        const errors = sample.reduce(
            (count, record) =>
                count + Number(record.senderBit !== record.receiverBit),
            0
        );

        const qber = errors / sample.length;

        const decision = this.policy.evaluate({
            qber,
            sampleSize: sample.length,
            remainingBits: remaining.length,
            authenticated: this.#config.authenticated
        });

        this.#verification = sample;
        this.#remainingBits = decision.eligible ? remaining : [];

        this.#record('SECURITY_EVALUATION', {
            sampleSize,
            errors,
            qber,
            failures: decision.failures
        });

        return {
            errors,
            qber,
            sampleSize,
            remainingBits: remaining.length,
            decision
        };
    }

    async execute() {
        if (this.#state !== SessionState.CREATED) {
            throw new ProtocolError('A session can only execute once.');
        }

        try {
            this.#transmit();

            // Yield control between expensive stages so other event-loop
            // operations can run during large experiments.
            await new Promise(resolve => setImmediate(resolve));

            this.#sift();

            await new Promise(resolve => setImmediate(resolve));

            const verification = this.#verify();

            this.#transition(
                verification.decision.eligible
                    ? SessionState.ACCEPTED
                    : SessionState.ABORTED
            );

            const fingerprint = verification.decision.eligible
                ? crypto.createHash('sha256')
                    .update(this.#remainingBits.join(''))
                    .digest('hex')
                : null;

            const report = Object.freeze({
                sessionId: this.id,
                state: this.#state,
                transmittedBits: this.#records.length,
                siftedBits: this.#sifted.length,
                verificationSampleSize: verification.sampleSize,
                errors: verification.errors,
                qber: Number(verification.qber.toFixed(6)),
                securityDecision: verification.decision,
                demonstrationFingerprint: fingerprint,
                warnings: [
                    'Classical simulation only.',
                    'No physical quantum channel is implemented.',
                    'No finite-key security proof is implemented.',
                    'No authenticated key exchange or information reconciliation is implemented.',
                    'SHA-256 fingerprint is not a production QKD key.'
                ]
            });

            this.#record('SESSION_FINISHED', {
                state: this.#state
            });

            this.emit('completed', report);

            return report;

        } catch (error) {
            this.#state = SessionState.FAILED;

            this.#record('SESSION_FAILED', {
                error: error.message
            });

            this.emit('failure', error);

            throw error;
        }
    }
}

class ExperimentService {
    async runMany({
        repetitions = 10,
        transmissionCount = 2048,
        channelNoise = 0.01,
        eveProbability = 0
    } = {}) {
        if (
            !Number.isInteger(repetitions) ||
            repetitions < 1 ||
            repetitions > 1000
        ) {
            throw new ValidationError('Repetitions must be between 1 and 1000.');
        }

        const results = [];

        for (let i = 0; i < repetitions; i++) {
            const session = new BB84Session({
                transmissionCount,
                channelNoise,
                eveProbability
            });

            session.on('audit', entry => {
                if (entry.event === 'SECURITY_EVALUATION') {
                    // Audit records contain metadata, not key material.
                    process.stdout.write(
                        `Session ${i + 1}: QBER evaluation recorded.\n`
                    );
                }
            });

            try {
                results.push(await session.execute());
            } catch (error) {
                results.push({
                    sessionId: session.id,
                    state: SessionState.FAILED,
                    error: error.message
                });
            }
        }

        const completed = results.filter(
            result => Number.isFinite(result.qber)
        );

        const qberValues = completed.map(result => result.qber);

        return Object.freeze({
            repetitions,
            completed: completed.length,
            failed: repetitions - completed.length,
            accepted: completed.filter(
                result => result.state === SessionState.ACCEPTED
            ).length,
            aborted: completed.filter(
                result => result.state === SessionState.ABORTED
            ).length,
            meanQber: qberValues.length
                ? qberValues.reduce((a, b) => a + b, 0) / qberValues.length
                : null,
            results
        });
    }
}

async function saveReport(report, filename) {
    const absolute = path.resolve(filename);

    if (path.extname(absolute).toLowerCase() !== '.json') {
        throw new ValidationError('Report filename must end in .json.');
    }

    const directory = path.dirname(absolute);
    const temporary = path.join(
        directory,
        `.${path.basename(absolute)}.${crypto.randomUUID()}.tmp`
    );

    try {
        await fs.mkdir(directory, { recursive: true });

        await fs.writeFile(
            temporary,
            JSON.stringify(report, null, 2),
            { encoding: 'utf8', flag: 'wx', mode: 0o600 }
        );

        await fs.rename(temporary, absolute);

    } catch (error) {
        await fs.rm(temporary, { force: true }).catch(() => {});
        throw error;
    }
}

async function runTests() {
    const policy = new SecurityPolicy();

    const valid = policy.evaluate({
        qber: 0.02,
        sampleSize: 100,
        remainingBits: 200,
        authenticated: true
    });

    if (!valid.eligible) {
        throw new Error('Clean channel policy test failed.');
    }

    const rejected = policy.evaluate({
        qber: 0.30,
        sampleSize: 100,
        remainingBits: 200,
        authenticated: true
    });

    if (rejected.eligible) {
        throw new Error('High QBER policy test failed.');
    }

    const unauthenticated = policy.evaluate({
        qber: 0,
        sampleSize: 100,
        remainingBits: 200,
        authenticated: false
    });

    if (unauthenticated.eligible) {
        throw new Error('Authentication policy test failed.');
    }

    let invalidRejected = false;

    try {
        new BB84Session({ channelNoise: 2 });
    } catch (error) {
        invalidRejected = error instanceof ValidationError;
    }

    if (!invalidRejected) {
        throw new Error('Input validation test failed.');
    }

    console.log('All policy and validation tests passed.');
}

async function main() {
    const args = process.argv.slice(2);

    if (args.includes('--test')) {
        await runTests();
        return;
    }

    const getValue = (name, fallback) => {
        const index = args.indexOf(name);
        return index >= 0 ? Number(args[index + 1]) : fallback;
    };

    const config = {
        transmissionCount: getValue('--bits', 2048),
        channelNoise: getValue('--noise', 0.01),
        eveProbability: getValue('--eve', 0),
        repetitions: getValue('--repetitions', 1)
    };

    const service = new ExperimentService();

    const report = config.repetitions === 1
        ? await new BB84Session(config).execute()
        : await service.runMany(config);

    console.log(JSON.stringify(report, null, 2));

    const outputIndex = args.indexOf('--output');

    if (outputIndex >= 0) {
        await saveReport(report, args[outputIndex + 1]);
        console.log('Report saved.');
    }
}

if (require.main === module) {
    main().catch(error => {
        console.error(`${error.name}: ${error.message}`);
        process.exitCode = 1;
    });
}

module.exports = {
    BB84Session,
    SecurityPolicy,
    ExperimentService,
    SessionState,
    Basis,
    ValidationError,
    ProtocolError
};
