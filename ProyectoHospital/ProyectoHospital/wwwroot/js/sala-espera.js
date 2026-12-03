(function () {
    'use strict';

    const contenedor = document.getElementById('salaEspera');
    if (!contenedor) return;

    const intervalo = 60000;

    async function actualizar() {
        if (document.querySelector('.modal.show')) return;

        try {
            const respuesta = await fetch(contenedor.dataset.url, {
                headers: { 'X-Requested-With': 'XMLHttpRequest' }
            });
            if (!respuesta.ok) return;
            contenedor.innerHTML = await respuesta.text();
        } catch {
            return;
        }
    }

    setInterval(actualizar, intervalo);
})();
