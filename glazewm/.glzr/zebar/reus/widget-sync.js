const CHANNEL_NAME = 'reus-widget-sync-v1';
const CLOUD_QUOTA_KEY = 'reus:cloud-quota:v1';
const CLOUD_QUOTA_TTL = 60_000;

export const widgetChannel = new BroadcastChannel(CHANNEL_NAME);
export const widgetInstanceId = globalThis.crypto?.randomUUID?.()
    ?? `${Date.now()}-${Math.random().toString(36).slice(2)}`;

async function withLock(name, callback) {
    if (!navigator.locks) return callback();
    return navigator.locks.request(`reus:${name}`, callback);
}

export function getCachedCloudQuota(load) {
    return withLock('cloud-quota', async () => {
        let cached;
        try {
            cached = JSON.parse(localStorage.getItem(CLOUD_QUOTA_KEY) ?? 'null');
        } catch {
            localStorage.removeItem(CLOUD_QUOTA_KEY);
        }

        if (
            cached &&
            Date.now() - cached.timestamp < CLOUD_QUOTA_TTL &&
            Array.isArray(cached.roots)
        ) {
            return cached.roots;
        }

        const roots = await load();
        localStorage.setItem(CLOUD_QUOTA_KEY, JSON.stringify({
            timestamp: Date.now(),
            roots,
        }));
        return roots;
    });
}
