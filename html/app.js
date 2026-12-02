// Job page: a list menu. Lua sends { action: 'menu', data: { show, title, items: [{ label, sub, disabled }] } }.
(() => {
    const $ = (s) => document.querySelector(s);
    const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    const IN_GAME = typeof window.GetParentResourceName === 'function';
    const post = (event, data) =>
        IN_GAME
            ? fetch(`https://${GetParentResourceName()}/${event}`, { method: 'POST', body: JSON.stringify(data || {}) }).catch(() => {})
            : console.log('[preview]', event, data);
    const X = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M18 6 6 18"/><path d="m6 6 12 12"/></svg>';

    function menu(d) {
        const el = $('#menu');
        el.classList.toggle('is-hidden', !d.show);
        if (!d.show) return;
        const items = Array.isArray(d.items) ? d.items : [];
        el.innerHTML = `
            <div class="v-panel job-menu__card">
                <header class="job-menu__head"><h3>${esc(d.title)}</h3><button type="button" class="job-menu__close" data-close title="Close">${X}</button></header>
                <div class="job-menu__list">
                    ${items.map((item, i) => `
                        <button type="button" class="job-menu__item${item.disabled ? ' is-disabled' : ''}" data-index="${i + 1}"${item.disabled ? ' disabled' : ''}>
                            <strong>${esc(item.label)}</strong>${item.sub ? `<small>${esc(item.sub)}</small>` : ''}
                        </button>`).join('') || '<p class="job-menu__empty">Nothing here</p>'}
                </div>
            </div>`;
    }

    $('#menu').addEventListener('click', (e) => {
        if (e.target.closest('[data-close]')) return post('menuClose');
        const item = e.target.closest('[data-index]');
        if (item && !item.disabled) post('menuSelect', { index: Number(item.dataset.index) });
    });
    window.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && !$('#menu').classList.contains('is-hidden')) post('menuClose');
    });

    const handlers = { menu };
    window.addEventListener('message', (e) => {
        const d = e.data || {};
        if (handlers[d.action]) handlers[d.action](d.data || {});
    });

    if (IN_GAME) {
        fetch(`https://${GetParentResourceName()}/vantaAccent`, { method: 'POST', body: '{}' })
            .then((r) => r.json())
            .then((d) => { if (d && /^#[0-9a-f]{3,8}$/i.test(d.accent || '')) document.documentElement.style.setProperty('--v-accent', d.accent); })
            .catch(() => {});
    }

    // Outside the game: a sample menu to check the layout
    if (!IN_GAME) {
        document.body.style.background = 'linear-gradient(180deg, #4b5563, #1f2937)';
        menu({ show: true, title: 'Available Trucks', items: [
            { label: 'Benson Box Truck', sub: '$125 deposit' },
            { label: 'Pounder Box Truck', sub: 'Needs 20 trucker reputation', disabled: true },
        ] });
    }
})();
