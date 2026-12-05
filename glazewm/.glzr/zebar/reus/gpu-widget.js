import React, { useEffect, useState } from 'https://esm.sh/react@18';
import { widgetChannel } from './widget-sync.js';

const h = React.createElement;
// Must match the GPU sampler argsRegex in zpack.json.
const GPU_SAMPLER = String.raw`& "$env:USERPROFILE\.glzr\zebar\reus\gpu-sampler.ps1"; exit $LASTEXITCODE`;
// Integrated GPUs reserve only a small carve-out and use shared system memory instead.
const INTEGRATED_DEDICATED_LIMIT = 512 * 1024 ** 2;
const GPU_LOCK = 'reus:gpu-sampler';
const GPU_RETRY_MS = 2000;
const GPU_STALE_MS = 12000;

/**
 * Streams GPU load and memory from gpu-sampler.ps1 and restarts it after each 300-sample run.
 * @param {{ shellSpawn: Function, killProcess: Function }} options
 * @returns {{ gpus: Array<object> | null, error: string | null }}
 */
export function useGpuSampler({ shellSpawn, killProcess }) {
    const [gpus, setGpus] = useState(null);
    const [error, setError] = useState(null);

    useEffect(() => {
        let cancelled = false;
        let sampler = null;
        let stdoutBuffer = '';
        let lastUpdate = 0;
        const applyMessage = message => {
            if (message.type === 'gpu-data') {
                lastUpdate = Date.now();
                setGpus(message.gpus);
                setError(null);
            } else if (message.type === 'gpu-error') {
                setError(message.error);
            }
        };
        const publish = message => {
            const stamped = { ...message, timestamp: Date.now() };
            widgetChannel.postMessage(stamped);
            applyMessage(stamped);
        };

        const onMessage = event => {
            const message = event.data;
            if (
                !message ||
                typeof message.timestamp !== 'number' ||
                Date.now() - message.timestamp > GPU_STALE_MS
            ) return;
            if (message.type === 'gpu-data' && Array.isArray(message.gpus)) applyMessage(message);
            else if (message.type === 'gpu-error' && typeof message.error === 'string') applyMessage(message);
        };
        widgetChannel.addEventListener('message', onMessage);

        const runSampler = () => new Promise(resolve => {
            let completed = false;
            let stderrText = '';
            const finish = result => {
                if (completed) return;
                completed = true;
                if (sampler === result.process) sampler = null;
                resolve({ stderr: stderrText, ...result });
            };

            shellSpawn('powershell', ['-NoProfile', '-NonInteractive', '-Command', GPU_SAMPLER])
                .then(process => {
                    if (cancelled) {
                        killProcess(process);
                        finish({ code: null, process });
                        return;
                    }
                    sampler = process;

                    process.onStdout(data => {
                        stdoutBuffer += data;
                        const lines = stdoutBuffer.split(/\r?\n/);
                        stdoutBuffer = lines.pop() ?? '';
                        const line = lines.map(item => item.trim()).filter(Boolean).at(-1);
                        if (!line || cancelled) return;
                        try {
                            const parsed = JSON.parse(line);
                            if (!Array.isArray(parsed)) throw new Error('Expected a GPU array.');
                            publish({ type: 'gpu-data', gpus: parsed });
                        } catch (parseError) {
                            publish({ type: 'gpu-error', error: `Invalid GPU sampler output: ${parseError.message}` });
                        }
                    });

                    process.onStderr(data => {
                        stderrText = `${stderrText}${data}`.slice(-500);
                    });

                    // Zebar's typings say `exitCode`, but the Rust payload serializes `code`.
                    process.onExit(status => {
                        const exitCode = status.code ?? status.exitCode;
                        finish({ code: exitCode, process });
                    });
                })
                .catch(spawnError => finish({ code: null, error: String(spawnError) }));
        });

        const pause = () => new Promise(resolve => setTimeout(resolve, GPU_RETRY_MS));
        const runAsLeader = async () => {
            while (!cancelled) {
                const result = await runSampler();
                if (cancelled) break;
                if (result.code !== 0) {
                    const message = result.error || [
                        result.stderr?.trim(),
                        `GPU sampler exited with code ${result.code}.`,
                    ].filter(Boolean).join('\n');
                    publish({ type: 'gpu-error', error: message.trim() });
                    await pause();
                }
            }
        };

        const tryAcquire = async () => {
            try {
                await navigator.locks.request(GPU_LOCK, { ifAvailable: true }, lock => {
                    if (!lock || cancelled) return;
                    return runAsLeader();
                });
            } catch (lockError) {
                if (!cancelled) publish({
                    type: 'gpu-error',
                    error: `Could not coordinate GPU sampler: ${String(lockError)}`,
                });
                return;
            }
            if (!cancelled) setTimeout(tryAcquire, GPU_RETRY_MS);
        };

        if (navigator.locks) {
            tryAcquire();
        } else {
            setError('Web Locks API unavailable; shared GPU sampler not started.');
        }

        const staleTimer = setInterval(() => {
            if (lastUpdate && Date.now() - lastUpdate > GPU_STALE_MS) {
                lastUpdate = 0;
                setGpus(null);
                setError('GPU sampler data timed out; waiting for a new sample.');
            }
        }, GPU_RETRY_MS);

        return () => {
            cancelled = true;
            clearInterval(staleTimer);
            widgetChannel.removeEventListener('message', onMessage);
            if (sampler) killProcess(sampler);
        };
    }, [shellSpawn, killProcess]);

    return { gpus, error };
}

function getLoad(gpus) {
    return gpus?.length ? Math.max(...gpus.map(gpu => gpu.load)) : null;
}

function getMemory(gpu) {
    const integrated = gpu.dedicatedTotal < INTEGRATED_DEDICATED_LIMIT;
    return integrated
        ? { integrated, used: gpu.shared, total: gpu.sharedTotal }
        : { integrated, used: gpu.dedicated, total: gpu.dedicatedTotal };
}

/** Bar item showing the load of the busiest GPU. */
export function GpuButton({ gpus, error, open, onClick }) {
    const load = getLoad(gpus);
    return h(
        'button',
        {
            type: 'button',
            className: `gpu bar-action expandable ${open ? 'open' : ''}`,
            onClick,
            'aria-label': 'Show GPU memory details',
            'aria-expanded': open,
            title: error ?? undefined,
        },
        h('i', { className: 'nf nf-md-expansion_card' }),
        h(
            'span',
            { className: load > 85 ? 'high-usage' : '' },
            load === null ? (error ? '!' : '…') : `${load}%`,
        ),
    );
}

/** Dropdown listing VRAM per GPU. Integrated GPUs show shared system memory. */
export function GpuDetails({ gpus, error, Meter, formatBytes }) {
    return h(
        React.Fragment,
        null,
        error && h('div', { className: 'dropdown-error' }, error),
        !gpus && !error && h('div', { className: 'dropdown-empty' }, 'Sampling…'),
        gpus && !gpus.length && h('div', { className: 'dropdown-empty' }, 'No GPUs found.'),
        gpus?.length > 0 &&
            h(
                'div',
                { className: 'disk-list' },
                gpus.map(gpu => {
                    const memory = getMemory(gpu);
                    const usage = memory.total > 0 ? Math.min(100, (memory.used / memory.total) * 100) : 0;
                    return h(
                        'div',
                        { className: 'disk-item gpu-item', key: gpu.name },
                        h(
                            'div',
                            { className: 'dropdown-header' },
                            h('span', null, gpu.name),
                            h('span', null, `${Math.round(usage)}%`),
                        ),
                        h(Meter, { percent: usage, className: 'disk-meter' }),
                        h(
                            'div',
                            { className: 'disk-values' },
                            h(
                                'div',
                                { className: 'disk-value' },
                                h('span', null, formatBytes(memory.used)),
                                h('span', { className: 'disk-value-label' }, 'Used'),
                            ),
                            h(
                                'div',
                                { className: 'disk-value' },
                                h('span', null, formatBytes(Math.max(0, memory.total - memory.used))),
                                h('span', { className: 'disk-value-label' }, 'Free'),
                            ),
                        ),
                        h(
                            'div',
                            { className: 'disk-meta' },
                            `${formatBytes(memory.total)} ${memory.integrated ? 'shared memory' : 'VRAM'} · 3D load ${gpu.load}%`,
                        ),
                    );
                }),
            ),
    );
}
