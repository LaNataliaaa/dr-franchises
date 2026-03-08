const dashboard = document.getElementById('dashboard');

window.addEventListener('message', (event) => {
    const data = event.data;
    if (data.action === 'openDashboard') {
        renderDashboard(data);
        dashboard.classList.remove('hidden');
    }
});

function renderDashboard(data) {
    const f = data.franchise;
    document.getElementById('franchise-name').textContent = f.name || 'Mi Franquicia';
    document.getElementById('stat-rating').textContent = (data.avgRating || 0).toFixed(1);
    document.getElementById('stat-vault').textContent = '$' + (f.vault || 0).toLocaleString();
    document.getElementById('stat-level').textContent = f.level || 1;
    document.getElementById('stat-employees').textContent = (data.employees || []).length;

    const txList = document.getElementById('transactions-list');
    txList.innerHTML = '';

    (data.transactions || []).forEach(tx => {
        const isPositive = tx.amount > 0;
        const item = document.createElement('div');
        item.className = `tx-item ${isPositive ? 'positive' : 'negative'}`;
        item.innerHTML = `
            <span class="tx-desc">${tx.description || tx.type}</span>
            <span class="tx-amount ${isPositive ? 'positive' : 'negative'}">
                ${isPositive ? '+' : ''}$${Math.abs(tx.amount).toLocaleString()}
            </span>
        `;
        txList.appendChild(item);
    });

    if ((data.transactions || []).length === 0) {
        txList.innerHTML = '<div style="text-align:center;color:#666;padding:20px;">No hay transacciones aún</div>';
    }
}

function closeDashboard() {
    dashboard.classList.add('hidden');
    fetch(`https://${GetParentResourceName()}/closeDashboard`, { method: 'POST', body: JSON.stringify({}) });
}

document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') closeDashboard();
});
