import React, { useEffect, useRef, useState } from 'https://esm.sh/react@18';

const h = React.createElement;
// Keep the height and duration in sync with cosmic-island.css.
const EXPANSION_HEIGHT = 360;
const TRANSITION_MS = 560;

function startBlackHole(canvas) {
    const context = canvas.getContext('2d');
    if (!context) throw new Error('The cosmic island requires a 2D canvas context.');

    let width;
    let height;
    function resize() {
        width = canvas.clientWidth;
        height = canvas.clientHeight;
        const scale = Math.min(window.devicePixelRatio || 1, 2);
        canvas.width = Math.round(width * scale);
        canvas.height = Math.round(height * scale);
        context.setTransform(scale, 0, 0, scale, 0, 0);
    }
    resize();
    const observer = new ResizeObserver(() => {
        resize();
        if (reducedMotion) draw(started);
    });
    observer.observe(canvas);

    const stars = Array.from({ length: 85 }, () => ({
        x: Math.random(),
        y: Math.random(),
        radius: 0.3 + Math.random() * 0.8,
        phase: Math.random() * Math.PI * 2,
    }));
    const particles = Array.from({ length: 760 }, () => ({
        radius: 49 + Math.random() ** 0.65 * 112,
        angle: Math.random() * Math.PI * 2,
        speed: 0.2 + Math.random() * 0.15,
        size: 0.4 + Math.random() * 1.1,
        length: 0.06 + Math.random() * 0.16,
    }));
    // Radius where the photon ring is still opaque; the front disk pass is clipped to it so no
    // translucent area is painted twice.
    const SHADOW_EDGE = 40.5;
    let frame;
    const started = performance.now();
    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

    function draw(now) {
        const time = reducedMotion ? 0 : (now - started) / 1000;
        context.clearRect(0, 0, width, height);
        for (const star of stars) {
            context.fillStyle = `rgba(211, 218, 255, ${0.3 + 0.35 * (1 + Math.sin(time * 0.7 + star.phase)) / 2})`;
            context.beginPath();
            context.arc(star.x * width, star.y * height, star.radius, 0, Math.PI * 2);
            context.fill();
        }

        context.save();
        const orbitScale = Math.min(width / 452, height / 272);
        context.translate(width / 2, height * 0.47);
        context.scale(orbitScale, orbitScale);
        context.rotate(-0.13);
        const halo = context.createRadialGradient(0, 0, 25, 0, 0, 160);
        halo.addColorStop(0, 'rgba(255, 195, 128, 0.12)');
        halo.addColorStop(0.45, 'rgba(145, 105, 240, 0.1)');
        halo.addColorStop(1, 'rgba(145, 105, 240, 0)');
        context.fillStyle = halo;
        context.fillRect(-170, -130, 340, 260);

        // The whole disk is drawn behind the shadow; only the part crossing the shadow is redrawn in
        // front, so the two passes never meet on a visible straight seam.
        function disk(front) {
            context.save();
            if (front) {
                context.beginPath();
                context.arc(0, 0, SHADOW_EDGE, 0, Math.PI);
                context.clip();
            }
            const glow = context.createLinearGradient(-160, 0, 160, 0);
            glow.addColorStop(0, 'rgba(255, 128, 63, 0)');
            glow.addColorStop(0.3, 'rgba(255, 226, 170, 0.55)');
            glow.addColorStop(0.5, 'rgba(255, 174, 91, 0.35)');
            glow.addColorStop(1, 'rgba(165, 103, 238, 0)');
            context.fillStyle = glow;
            context.beginPath();
            context.ellipse(0, 0, 161, 37, 0, 0, Math.PI * 2);
            // Hidden under the opaque photon ring and wider than the front clip, so neither edge shows.
            context.ellipse(0, 0, 41, 9, 0, 0, Math.PI * 2);
            context.fill('evenodd');
            context.globalCompositeOperation = 'screen';
            context.lineCap = 'round';
            for (const particle of particles) {
                const angle = particle.angle + time * particle.speed * (100 / particle.radius);
                if (front && Math.sin(angle) < 0) continue;
                const heat = 1 - (particle.radius - 49) / 112;
                const beaming = 0.55 + 0.45 * (1 - Math.cos(angle)) / 2;
                context.strokeStyle = `rgba(255, ${Math.round(132 + heat * 98)}, ${Math.round(98 + heat * 104)}, ${(0.25 + heat * 0.65) * beaming})`;
                context.lineWidth = particle.size;
                context.beginPath();
                context.ellipse(0, 0, particle.radius, particle.radius * 0.23, 0, angle, angle + particle.length);
                context.stroke();
            }
            context.restore();
        }

        disk(false);
        const photonRing = context.createRadialGradient(0, 0, 29, 0, 0, 48);
        photonRing.addColorStop(0, '#03020a');
        photonRing.addColorStop(0.48, '#05030d');
        photonRing.addColorStop(0.6, 'rgba(255, 238, 204, 0.95)');
        photonRing.addColorStop(0.72, 'rgba(255, 159, 98, 0.45)');
        photonRing.addColorStop(1, 'rgba(176, 117, 244, 0)');
        context.fillStyle = photonRing;
        context.beginPath();
        context.arc(0, 0, 48, 0, Math.PI * 2);
        context.fill();

        // The upper arc suggests light bent around the far side of the disk; its ends fade into the disk plane.
        context.lineWidth = 1.2;
        context.shadowColor = '#ffb57d';
        context.shadowBlur = 12;
        for (let ring = 0; ring < 18; ring++) {
            const heat = 1 - ring / 18;
            const color = `255, ${Math.round(160 + heat * 80)}, ${Math.round(100 + heat * 100)}`;
            const fade = context.createLinearGradient(0, -14, 0, 4);
            fade.addColorStop(0, `rgba(${color}, ${heat * 0.5})`);
            fade.addColorStop(1, `rgba(${color}, 0)`);
            context.strokeStyle = fade;
            context.beginPath();
            // Starts on the photon ring so no dark band opens between the shadow and the arc.
            context.ellipse(0, 0, 41 + ring * 1.1, 41 + ring * 0.9, 0, Math.PI - 0.1, Math.PI * 2 + 0.1);
            context.stroke();
        }
        context.shadowBlur = 0;
        disk(true);
        context.restore();
        if (!reducedMotion) frame = requestAnimationFrame(draw);
    }

    draw(started);
    return () => {
        observer.disconnect();
        cancelAnimationFrame(frame);
    };
}

const DISK_INNER = 1.25;
const DISK_OUTER = 7.5;

// Disk emission as a function of radius in shadow radii: white-hot inside, fading to dim amber.
function diskHeat(radius) {
    return Math.min(1, (DISK_INNER / radius) ** 1.9);
}

function diskColor(heat, alpha) {
    return `rgba(${Math.round(225 + heat * 30)}, ${Math.round(138 + heat * 112)}, ${Math.round(78 + heat * 160)}, ${alpha})`;
}

// Neighbouring disk bands overlap by twice this (in shadow radii) and cross-fade, so no band edge shows.
const BAND_BLEND = 0.15;
// Streak count grows with band width so every band has the same streak coverage.
const STREAKS_PER_RADIUS = 1300;
// Texture pixels per shadow radius that the streak widths are tuned for.
const STREAK_REFERENCE_SCALE = 136;

// Face-on band of the disk between two radii (in shadow radii); the renderer squashes and rotates it.
// fadeStart/fadeEnd are the widths over which each edge fades out.
function createDiskTexture(size, { start, end, fadeStart, fadeEnd }) {
    const texture = document.createElement('canvas');
    texture.width = size;
    texture.height = size;
    const context = texture.getContext('2d');
    const center = size / 2;
    const pixelsPerRadius = center / end;
    const inner = start * pixelsPerRadius;
    const innerRadius = start;
    const outerRadius = end;
    const streakCount = Math.round(STREAKS_PER_RADIUS * (end - start));
    context.translate(center, center);

    const base = context.createRadialGradient(0, 0, inner, 0, 0, center);
    for (let stop = 0; stop <= 8; stop++) {
        const radius = innerRadius + (outerRadius - innerRadius) * stop / 8;
        const heat = diskHeat(radius);
        base.addColorStop(stop / 8, diskColor(heat, 0.03 + heat * 0.8));
    }
    context.fillStyle = base;
    context.beginPath();
    context.arc(0, 0, center, 0, Math.PI * 2);
    context.arc(0, 0, inner, 0, Math.PI * 2, true);
    context.fill();

    // Keeps streaks the same on-screen width regardless of the band's texture resolution.
    const lineScale = pixelsPerRadius / STREAK_REFERENCE_SCALE;
    function streak(radius, alpha, width) {
        const start = Math.random() * Math.PI * 2;
        context.globalAlpha = alpha;
        context.lineWidth = width * lineScale;
        context.beginPath();
        context.arc(0, 0, radius * pixelsPerRadius, start, start + 0.2 + Math.random() * 1.6);
        context.stroke();
    }

    context.globalCompositeOperation = 'lighter';
    for (let index = 0; index < streakCount; index++) {
        const radius = innerRadius + (outerRadius - innerRadius) * Math.random();
        const heat = diskHeat(radius);
        context.strokeStyle = diskColor(heat, 1);
        streak(radius, (0.04 + Math.random() * 0.16) * (0.08 + heat * 1.1), 0.6 + Math.random() * 1.6);
    }
    // Dark lanes break the glow into the filaments seen in the reference.
    context.globalCompositeOperation = 'destination-out';
    context.strokeStyle = '#000';
    for (let index = 0; index < streakCount / 4; index++) {
        streak(innerRadius + (outerRadius - innerRadius) * Math.random(), 0.1 + Math.random() * 0.3, 0.6 + Math.random() * 2.2);
    }

    // Linear fades at the edges; overlapping neighbours fade in and out over the same radii and sum to one.
    const span = end - start;
    const fade = context.createRadialGradient(0, 0, inner, 0, 0, center);
    fade.addColorStop(0, `rgba(0, 0, 0, ${fadeStart ? 0 : 1})`);
    fade.addColorStop(fadeStart / span, '#000');
    fade.addColorStop(1 - fadeEnd / span, '#000');
    fade.addColorStop(1, `rgba(0, 0, 0, ${fadeEnd ? 0 : 1})`);
    context.globalAlpha = 1;
    context.globalCompositeOperation = 'destination-in';
    context.fillStyle = fade;
    context.fillRect(-center, -center, size, size);
    return texture;
}

// Interstellar-style Gargantua: lensed far-side arcs over the shadow and a bright, Doppler-beamed front disk.
function startGargantua(canvas) {
    const context = canvas.getContext('2d');
    if (!context) throw new Error('The cosmic island requires a 2D canvas context.');
    const layer = document.createElement('canvas');
    const layerContext = layer.getContext('2d');
    const frontLayer = document.createElement('canvas');
    const frontContext = frontLayer.getContext('2d');

    const TILT = -0.2;
    const DISK_FLATTENING = 0.14;
    // Brightness of the far half of the disk, reached gradually above the disk plane.
    const FAR_SIDE_ALPHA = 0.4;
    const bands = [
        // Starts inside the shadow's radius and fades in, so the disk's inner edge never forms a corner
        // against the shadow.
        { inner: DISK_INNER, start: 0.95, end: 2.4 + BAND_BLEND, fadeStart: 0.45, fadeEnd: 2 * BAND_BLEND, size: 1024, speed: 0.16 },
        { inner: 2.4, start: 2.4 - BAND_BLEND, end: 4.2 + BAND_BLEND, fadeStart: 2 * BAND_BLEND, fadeEnd: 2 * BAND_BLEND, size: 1024, speed: 0.07 },
        { inner: 4.2, start: 4.2 - BAND_BLEND, end: DISK_OUTER, fadeStart: 2 * BAND_BLEND, fadeEnd: 0.8, size: 2048, speed: 0.03 },
    ];
    const rings = bands.map(band => ({ ...band, texture: createDiskTexture(band.size, band) }));
    // Lensing compresses the far side of the disk into a ring hugging the photon sphere.
    const lensedScale = ring => (1.04 + (ring.inner - DISK_INNER) * 0.25) / ring.inner;
    const LENSED_ALPHAS = [1, 0.6];
    const stars = Array.from({ length: 140 }, () => ({
        x: Math.random(),
        y: Math.random(),
        radius: 0.25 + Math.random() * 0.7,
        alpha: 0.12 + Math.random() * 0.4,
        phase: Math.random() * Math.PI * 2,
    }));

    let width;
    let height;
    let scale;
    function resize() {
        width = canvas.clientWidth;
        height = canvas.clientHeight;
        scale = Math.min(window.devicePixelRatio || 1, 1.5);
        for (const target of [canvas, layer, frontLayer]) {
            target.width = Math.round(width * scale);
            target.height = Math.round(height * scale);
        }
    }
    resize();

    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const started = performance.now();
    // The orbit is slow, so 30 fps looks identical and halves the cost of this full-screen scene.
    const FRAME_INTERVAL_MS = 1000 / 30 - 2;
    let lastDrawn = started;
    let frame;
    const observer = new ResizeObserver(() => {
        resize();
        draw(reducedMotion ? started : performance.now());
    });
    observer.observe(canvas);

    function tick(now) {
        frame = requestAnimationFrame(tick);
        if (now - lastDrawn < FRAME_INTERVAL_MS) return;
        lastDrawn = now;
        draw(now);
    }

    // clipTop/clipBottom are fractions of the ring's outer size along the disk's vertical axis.
    function drawRing(target, ring, radius, flattening, angle, alpha, clipTop = -1, clipBottom = 1) {
        const size = ring.end * radius;
        target.save();
        target.beginPath();
        target.rect(-size, clipTop * size, size * 2, (clipBottom - clipTop) * size);
        target.clip();
        target.globalAlpha = alpha;
        target.imageSmoothingQuality = 'high';
        target.scale(1, flattening);
        target.rotate(angle);
        target.drawImage(ring.texture, -size, -size, size * 2, size * 2);
        target.restore();
    }

    // Approaching (left) side of the disk is brighter; applied as an alpha mask in screen space.
    function applyBeaming(centerX, centerY, radius) {
        const dx = Math.cos(TILT);
        const dy = Math.sin(TILT);
        const mask = layerContext.createLinearGradient(
            centerX - 6 * radius * dx, centerY - 6 * radius * dy,
            centerX + 3 * radius * dx, centerY + 3 * radius * dy,
        );
        mask.addColorStop(0, 'rgba(0, 0, 0, 0.85)');
        mask.addColorStop(0.55, 'rgba(0, 0, 0, 1)');
        mask.addColorStop(1, 'rgba(0, 0, 0, 0.35)');
        layerContext.globalCompositeOperation = 'destination-in';
        layerContext.fillStyle = mask;
        layerContext.fillRect(0, 0, width, height);
        layerContext.globalCompositeOperation = 'source-over';
    }

    // Multiplies the layer's alpha by a gradient across the disk plane. Stops are [offset, alpha], with
    // offsets in CSS pixels along the plane's normal; positive offsets are on the near half.
    function maskAcrossPlane(target, centerX, centerY, stops, operation = 'destination-in') {
        const normalX = -Math.sin(TILT);
        const normalY = Math.cos(TILT);
        const first = stops[0][0];
        const last = stops[stops.length - 1][0];
        const mask = target.createLinearGradient(
            centerX + normalX * first, centerY + normalY * first,
            centerX + normalX * last, centerY + normalY * last,
        );
        for (const [offset, alpha] of stops) mask.addColorStop((offset - first) / (last - first), `rgba(0, 0, 0, ${alpha})`);
        target.setTransform(scale, 0, 0, scale, 0, 0);
        target.globalCompositeOperation = operation;
        target.fillStyle = mask;
        target.fillRect(0, 0, width, height);
        target.globalCompositeOperation = 'source-over';
    }

    function paintLayer(centerX, centerY, paint, clear = true) {
        layerContext.setTransform(scale, 0, 0, scale, 0, 0);
        if (clear) layerContext.clearRect(0, 0, width, height);
        layerContext.save();
        layerContext.translate(centerX, centerY);
        layerContext.rotate(TILT);
        paint(layerContext);
        layerContext.restore();
    }

    function composite(source, passes) {
        context.setTransform(1, 0, 0, 1, 0, 0);
        context.globalCompositeOperation = 'lighter';
        for (let pass = 0; pass < passes; pass++) context.drawImage(source, 0, 0);
        context.globalCompositeOperation = 'source-over';
        context.setTransform(scale, 0, 0, scale, 0, 0);
    }

    function draw(now) {
        const time = reducedMotion ? 0 : (now - started) / 1000;
        const radius = Math.min(height * 0.28, width * 0.16);
        const centerX = width * 0.78;
        const centerY = height * 0.34;
        const angles = rings.map(ring => -time * ring.speed);

        context.setTransform(scale, 0, 0, scale, 0, 0);
        const space = context.createRadialGradient(centerX, centerY, radius, centerX, centerY, Math.max(width, height));
        space.addColorStop(0, '#16110f');
        space.addColorStop(0.5, '#07070a');
        space.addColorStop(1, '#020203');
        context.fillStyle = space;
        context.fillRect(0, 0, width, height);
        for (const star of stars) {
            context.fillStyle = `rgba(220, 226, 255, ${star.alpha * (0.7 + 0.3 * Math.sin(time * 0.6 + star.phase))})`;
            context.beginPath();
            context.arc(star.x * width, star.y * height, star.radius, 0, Math.PI * 2);
            context.fill();
        }

        // Lensed images of the far side wrap over the shadow; their ends fade out across the disk plane.
        paintLayer(centerX, centerY, target => {
            LENSED_ALPHAS.forEach((alpha, index) => {
                const ring = rings[index];
                drawRing(target, ring, radius * lensedScale(ring), 0.96, angles[index], alpha);
            });
        });
        maskAcrossPlane(layerContext, centerX, centerY, [[-radius * 0.02, 1], [radius * 0.22, 0]]);
        // Fade the arc's outer rim gradually instead of ending at the texture edge.
        const rim = layerContext.createRadialGradient(centerX, centerY, radius * 1.6, centerX, centerY, radius * 2.45);
        rim.addColorStop(0, '#000');
        rim.addColorStop(0.5, 'rgba(0, 0, 0, 0.55)');
        rim.addColorStop(1, 'rgba(0, 0, 0, 0)');
        layerContext.globalCompositeOperation = 'destination-in';
        layerContext.fillStyle = rim;
        layerContext.fillRect(0, 0, width, height);
        layerContext.globalCompositeOperation = 'source-over';
        // The faint secondary image below the shadow is mostly hidden behind it, so a hard clip is fine.
        paintLayer(centerX, centerY, target => {
            drawRing(target, rings[0], radius * 0.46, 0.92, angles[0], 0.4, 0, 1);
        }, false);
        applyBeaming(centerX, centerY, radius);
        composite(layer, 1);

        // The whole disk is rendered once, then split into the part behind the shadow and the part
        // crossing in front of it with complementary masks, so the halves sum back to one seamless disk.
        paintLayer(centerX, centerY, target => {
            rings.forEach((ring, index) => drawRing(target, ring, radius, DISK_FLATTENING, angles[index], 1));
        });
        applyBeaming(centerX, centerY, radius);
        maskAcrossPlane(layerContext, centerX, centerY, [[-radius * 0.7, FAR_SIDE_ALPHA], [0, 1]]);
        frontContext.setTransform(1, 0, 0, 1, 0, 0);
        frontContext.clearRect(0, 0, frontLayer.width, frontLayer.height);
        frontContext.drawImage(layer, 0, 0);
        const split = [[-radius * 0.02, 0], [radius * 0.02, 1]];
        maskAcrossPlane(frontContext, centerX, centerY, split);
        maskAcrossPlane(layerContext, centerX, centerY, split, 'destination-out');
        composite(layer, 2);

        // Slightly larger than the disk's inner edge so the shadow covers where the far half meets it.
        const shadowRadius = radius * 1.05;
        context.fillStyle = '#000';
        context.beginPath();
        context.arc(centerX, centerY, shadowRadius, 0, Math.PI * 2);
        context.fill();
        context.save();
        context.strokeStyle = 'rgba(255, 244, 228, 0.95)';
        context.shadowColor = 'rgba(255, 214, 170, 0.9)';
        context.shadowBlur = radius * 0.08;
        context.lineWidth = Math.max(1, radius * 0.012);
        context.beginPath();
        context.arc(centerX, centerY, shadowRadius * 1.015, 0, Math.PI * 2);
        context.stroke();
        context.restore();

        const planetX = centerX - radius * 2.4;
        const planetY = centerY + radius * 0.35;
        const planetRadius = Math.max(2.5, radius * 0.055);
        const planet = context.createRadialGradient(planetX + planetRadius * 0.5, planetY - planetRadius * 0.3, 0, planetX, planetY, planetRadius);
        planet.addColorStop(0, '#3a3430');
        planet.addColorStop(0.6, '#141212');
        planet.addColorStop(1, '#050505');
        context.fillStyle = planet;
        context.beginPath();
        context.arc(planetX, planetY, planetRadius, 0, Math.PI * 2);
        context.fill();

        composite(frontLayer, 2);

        // Elongated bloom along the white-hot inner disk, plus a soft scatter halo.
        context.globalCompositeOperation = 'lighter';
        context.save();
        context.translate(centerX, centerY);
        context.rotate(TILT);
        context.scale(1, 0.16);
        const diskGlow = context.createRadialGradient(-radius * 0.9, radius, 0, -radius * 0.9, radius, radius * 3.6);
        diskGlow.addColorStop(0, 'rgba(255, 242, 222, 0.5)');
        diskGlow.addColorStop(0.35, 'rgba(255, 200, 150, 0.16)');
        diskGlow.addColorStop(1, 'rgba(255, 180, 120, 0)');
        context.fillStyle = diskGlow;
        context.fillRect(-radius * 4.5, -radius * 3, radius * 9, radius * 8);
        context.restore();

        const bloom = context.createRadialGradient(centerX - radius, centerY, radius * 0.5, centerX - radius, centerY, radius * 4);
        bloom.addColorStop(0, 'rgba(255, 214, 170, 0.12)');
        bloom.addColorStop(1, 'rgba(255, 214, 170, 0)');
        context.fillStyle = bloom;
        context.fillRect(0, 0, width, height);
        context.globalCompositeOperation = 'source-over';
    }

    draw(started);
    if (!reducedMotion) frame = requestAnimationFrame(tick);
    return () => {
        observer.disconnect();
        cancelAnimationFrame(frame);
    };
}

const SHAKE_REDUCED = window.matchMedia('(prefers-reduced-motion: reduce)');

function ShutdownButton({ disabled, running, preview, onShutdown }) {
    const HOLD_MS = 3000;
    const [progress, setProgress] = useState(null);
    const holdRef = useRef(null);
    const disabledRef = useRef(disabled);
    const onShutdownRef = useRef(onShutdown);
    disabledRef.current = disabled;
    onShutdownRef.current = onShutdown;

    function cancelHold(reset = true) {
        const hold = holdRef.current;
        if (!hold) return;
        holdRef.current = null;
        cancelAnimationFrame(hold.frame);
        hold.element.style.translate = '';
        if (hold.input === 'pointer' && hold.element.hasPointerCapture(hold.id)) {
            hold.element.releasePointerCapture(hold.id);
        }
        if (reset) setProgress(null);
    }

    function startHold(input, id, element) {
        if (disabledRef.current || holdRef.current || document.hidden) return;
        const hold = { input, id, element, started: performance.now(), frame: 0 };
        holdRef.current = hold;
        setProgress(0);

        function tick(now) {
            if (holdRef.current !== hold) return;
            if (disabledRef.current || document.hidden) {
                cancelHold();
                return;
            }
            const elapsed = now - hold.started;
            if (elapsed >= HOLD_MS) {
                cancelHold();
                onShutdownRef.current();
                return;
            }
            setProgress(elapsed / HOLD_MS);
            if (!SHAKE_REDUCED.matches) {
                // Two detuned sines per axis read as jitter; amplitude ramps up through the hold.
                const amplitude = 0.3 + 2.7 * (elapsed / HOLD_MS) ** 1.6;
                const x = amplitude * (0.65 * Math.sin(now * 0.061) + 0.35 * Math.sin(now * 0.097));
                const y = amplitude * 0.6 * (0.65 * Math.sin(now * 0.073 + 0.8) + 0.35 * Math.sin(now * 0.109));
                hold.element.style.translate = `${x.toFixed(2)}px ${y.toFixed(2)}px`;
            }
            hold.frame = requestAnimationFrame(tick);
        }
        hold.frame = requestAnimationFrame(tick);
    }

    useEffect(() => {
        const blur = () => cancelHold();
        const visibility = () => {
            if (document.hidden) cancelHold();
        };
        const keydown = event => {
            if (event.key === 'Escape') cancelHold();
        };
        window.addEventListener('blur', blur);
        window.addEventListener('keydown', keydown);
        document.addEventListener('visibilitychange', visibility);
        return () => {
            window.removeEventListener('blur', blur);
            window.removeEventListener('keydown', keydown);
            document.removeEventListener('visibilitychange', visibility);
            cancelHold(false);
        };
    }, []);

    useEffect(() => {
        if (disabled) cancelHold();
    }, [disabled]);

    // A hold must finish in the mode it started in.
    useEffect(() => {
        cancelHold();
    }, [preview]);

    const action = preview ? 'preview' : 'shut down';

    return h('button', {
        type: 'button',
        className: `cosmic-shutdown-button${progress !== null ? ' holding' : ''}${running ? ' running' : ''}${preview ? ' preview' : ''}`,
        style: { '--shutdown-progress': progress ?? 0 },
        disabled,
        'aria-label': running ? (preview ? 'Preview running' : 'Shutdown animation running') : `Hold for 3 seconds to ${action}`,
        onPointerDown: event => {
            if (event.button !== 0 || !event.isPrimary || disabledRef.current || holdRef.current) return;
            event.preventDefault();
            event.currentTarget.focus();
            startHold('pointer', event.pointerId, event.currentTarget);
            if (holdRef.current) event.currentTarget.setPointerCapture(event.pointerId);
        },
        onPointerMove: event => {
            const hold = holdRef.current;
            if (hold?.input !== 'pointer' || hold.id !== event.pointerId) return;
            const bounds = event.currentTarget.getBoundingClientRect();
            if (!(event.buttons & 1) || event.clientX < bounds.left || event.clientX > bounds.right ||
                event.clientY < bounds.top || event.clientY > bounds.bottom) {
                cancelHold();
            }
        },
        onPointerUp: event => {
            if (event.button === 0 && holdRef.current?.input === 'pointer' && holdRef.current.id === event.pointerId) {
                cancelHold();
            }
        },
        onPointerCancel: event => {
            if (holdRef.current?.input === 'pointer' && holdRef.current.id === event.pointerId) cancelHold();
        },
        onPointerLeave: event => {
            if (holdRef.current?.input === 'pointer' && holdRef.current.id === event.pointerId) cancelHold();
        },
        onLostPointerCapture: event => {
            if (holdRef.current?.input === 'pointer' && holdRef.current.id === event.pointerId) cancelHold();
        },
        onKeyDown: event => {
            if (event.key !== ' ' && event.key !== 'Enter') return;
            event.preventDefault();
            if (!event.repeat) startHold('keyboard', event.key, event.currentTarget);
        },
        onKeyUp: event => {
            if (event.key !== ' ' && event.key !== 'Enter') return;
            event.preventDefault();
            if (holdRef.current?.input === 'keyboard' && holdRef.current.id === event.key) cancelHold();
        },
        onBlur: () => cancelHold(),
    },
        h('svg', { className: 'cosmic-shutdown-icon', viewBox: '0 0 24 24', 'aria-hidden': true },
            h('circle', { className: 'cosmic-shutdown-track', cx: 12, cy: 12, r: 10.5 }),
            h('circle', {
                className: 'cosmic-shutdown-ring',
                cx: 12, cy: 12, r: 10.5,
                pathLength: 1,
                strokeDasharray: 1,
                strokeDashoffset: 1 - (progress ?? 0),
            }),
            h('path', { className: 'cosmic-shutdown-glyph', d: 'M12 5.5v6M7.8 7.6a6 6 0 1 0 8.4 0' }),
        ),
        h('span', { className: 'cosmic-shutdown-label' }, 'Shut Down'),
    );
}

function PreviewToggle({ checked, disabled, onChange }) {
    return h('label', { className: `cosmic-preview-toggle${checked ? ' on' : ''}`, title: 'Preview only (no shutdown)' },
        h('input', {
            type: 'checkbox',
            className: 'cosmic-preview-input',
            checked,
            disabled,
            'aria-label': 'Preview only (no shutdown)',
            onChange: event => onChange(event.currentTarget.checked),
        }),
        h('svg', { className: 'cosmic-preview-eye', viewBox: '0 0 24 24', 'aria-hidden': true },
            checked
                ? h(React.Fragment, null,
                    h('path', { className: 'eye-lid', d: 'M2.5 12C5 7.5 8.3 5.5 12 5.5s7 2 9.5 6.5c-2.5 4.5-5.8 6.5-9.5 6.5S5 16.5 2.5 12Z' }),
                    h('circle', { className: 'eye-iris', cx: 12, cy: 12, r: 3.4 }),
                    h('circle', { className: 'eye-glint', cx: 13.2, cy: 10.8, r: 0.9 }),
                )
                : h(React.Fragment, null,
                    h('path', { className: 'eye-lid', d: 'M2.5 10.5C5 14.5 8.3 16 12 16s7-1.5 9.5-5.5' }),
                    h('path', { className: 'eye-lash', d: 'M5.2 13.6 3.8 15.6M9 15.5l-.6 2.3M15 15.5l.6 2.3M18.8 13.6l1.4 2' }),
                ),
        ),
        h('span', { className: 'cosmic-preview-text', 'aria-hidden': true }, 'Preview'),
    );
}

export default function CosmicIsland({
    open,
    hasDropdown,
    clockRef,
    onClose,
    onShutdown,
    shutdownRunning,
    resizeWindow,
    barHeight,
    onFullscreenChange,
}) {
    const [present, setPresent] = useState(false);
    const [expanded, setExpanded] = useState(false);
    const [geometry, setGeometry] = useState(null);
    const [error, setError] = useState(null);
    const [fullScreen, setFullScreen] = useState(false);
    const [displayFullScreen, setDisplayFullScreen] = useState(false);
    const [preview, setPreview] = useState(false);
    const canvasRef = useRef(null);
    const presentRef = useRef(false);
    const onCloseRef = useRef(onClose);
    const shutdownRunningRef = useRef(shutdownRunning);
    const fullScreenRef = useRef(false);
    onCloseRef.current = onClose;
    shutdownRunningRef.current = shutdownRunning;

    useEffect(() => {
        onFullscreenChange(open && !hasDropdown && fullScreen);
    }, [open, hasDropdown, fullScreen, onFullscreenChange]);

    useEffect(() => {
        let cancelled = false;
        let frame;
        let timer;

        if (hasDropdown) {
            presentRef.current = false;
            fullScreenRef.current = false;
            setPresent(false);
            setExpanded(false);
            setFullScreen(false);
        } else if (open) {
            const clock = clockRef.current.getBoundingClientRect();
            const shoulderWidth = parseFloat(getComputedStyle(clockRef.current).getPropertyValue('--panel-shoulder'));
            const restoring = fullScreenRef.current && !fullScreen;
            fullScreenRef.current = fullScreen;
            const margin = fullScreen ? 0 : shoulderWidth + 16;
            const width = fullScreen ? window.innerWidth : Math.min(640, window.innerWidth - margin * 2);
            const height = fullScreen ? window.screen.height - barHeight : EXPANSION_HEIGHT;
            const applyGeometry = () => {
                setDisplayFullScreen(fullScreen);
                setGeometry({
                    '--island-width': `${width}px`,
                    '--island-height': `${height}px`,
                    '--panel-shoulder': `${fullScreen ? 0 : shoulderWidth}px`,
                    '--clock-width': `${clock.width}px`,
                    left: fullScreen ? width / 2 : Math.max(width / 2 + margin, Math.min(window.innerWidth - width / 2 - margin, clock.left + clock.width / 2)),
                });
            };
            presentRef.current = true;
            setPresent(true);
            if (restoring) {
                applyGeometry();
                timer = setTimeout(() => resizeWindow(barHeight + height + 16, true), TRANSITION_MS);
                return () => {
                    cancelled = true;
                    clearTimeout(timer);
                };
            }
            if (!fullScreen) applyGeometry();
            // Reserve the full native window before revealing the expanding panel.
            resizeWindow(barHeight + height + (fullScreen ? 0 : 16), true).then(() => {
                if (cancelled) return;
                if (fullScreen) applyGeometry();
                frame = requestAnimationFrame(() => {
                    frame = requestAnimationFrame(() => !cancelled && setExpanded(true));
                });
            });
        } else if (presentRef.current) {
            setExpanded(false);
            timer = setTimeout(() => {
                presentRef.current = false;
                setPresent(false);
                setFullScreen(false);
                fullScreenRef.current = false;
                resizeWindow(barHeight, false);
            }, TRANSITION_MS);
        }

        return () => {
            cancelled = true;
            cancelAnimationFrame(frame);
            clearTimeout(timer);
        };
    }, [open, hasDropdown, fullScreen, clockRef, resizeWindow, barHeight]);

    useEffect(() => {
        if (!present) return;
        const close = () => onCloseRef.current();
        const blur = () => {
            if (!shutdownRunningRef.current) close();
        };
        const keydown = event => {
            if (event.key === 'Escape' && !shutdownRunningRef.current) close();
        };
        window.addEventListener('blur', blur);
        window.addEventListener('keydown', keydown);
        return () => {
            window.removeEventListener('blur', blur);
            window.removeEventListener('keydown', keydown);
        };
    }, [present]);

    useEffect(() => {
        if (!present) return;
        let stopAnimation;
        try {
            stopAnimation = (displayFullScreen ? startGargantua : startBlackHole)(canvasRef.current);
            setError(null);
        } catch (error) {
            console.error('Failed to render cosmic island', error);
            setError(String(error));
        }
        return () => stopAnimation?.();
    }, [present, displayFullScreen]);

    useEffect(() => () => {
        if (presentRef.current) resizeWindow(barHeight, false);
    }, [resizeWindow, barHeight]);

    if (!present) return null;
    return h(React.Fragment, null,
        h('div', { className: 'cosmic-backdrop', onClick: onClose }),
        h('section', {
            className: `cosmic-island bar-panel ${expanded ? 'expanded' : ''} ${displayFullScreen ? 'fullscreen' : ''}`,
            style: geometry,
            'aria-label': 'Singularity observatory',
        },
            h('div', { className: 'cosmic-surface bar-panel-surface' },
                h('div', { className: 'cosmic-content' },
                    h('canvas', { ref: canvasRef, className: 'cosmic-canvas', 'aria-hidden': true }),
                    h('header', { className: 'cosmic-header' },
                        h('div', null,
                            h('span', { className: 'cosmic-eyebrow' }, 'DEEP SPACE / 001'),
                            h('h2', null, displayFullScreen ? 'Gargantua' : 'Singularity'),
                        ),
                        h('div', { className: 'cosmic-actions' },
                            h('button', {
                                type: 'button',
                                className: 'cosmic-expand',
                                onClick: () => setFullScreen(current => !current),
                                'aria-label': fullScreen ? 'Restore observatory size' : 'Expand observatory to screen',
                                'aria-pressed': fullScreen,
                            }, fullScreen ? '\u2199' : '\u2197'),
                            h('button', { type: 'button', className: 'cosmic-close', onClick: onClose, 'aria-label': 'Close observatory' }, '\u00d7'),
                        ),
                    ),
                    error && h('div', { className: 'cosmic-error', role: 'alert' }, error),
                    h('footer', { className: 'cosmic-footer' },
                        h('span', { className: 'cosmic-status' }, 'LIVE ORBIT'),
                        h('p', null, 'Time bends. Take a breath.'),
                        h('div', { className: 'cosmic-shutdown-row' },
                            h(ShutdownButton, {
                                disabled: shutdownRunning || !open || hasDropdown,
                                running: shutdownRunning,
                                preview,
                                onShutdown: () => {
                                    shutdownRunningRef.current = true;
                                    onShutdown({ preview });
                                    // The helper process is owned by the bar, so closing keeps it running.
                                    onCloseRef.current();
                                },
                            }),
                            h(PreviewToggle, {
                                checked: preview,
                                disabled: shutdownRunning,
                                onChange: setPreview,
                            }),
                        ),
                    ),
                ),
            ),
        ),
    );
}
