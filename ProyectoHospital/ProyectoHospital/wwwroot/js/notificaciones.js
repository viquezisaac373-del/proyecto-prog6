(function () {
    'use strict';

    const campana = document.querySelector('.notificaciones-campana[data-panel-url]');
    const panel = document.getElementById('panelNotificaciones');
    if (!campana || !panel) return;

    const cabeceras = { 'X-Requested-With': 'XMLHttpRequest' };

    function actualizarContador(nuevas) {
        let contador = campana.querySelector('.notificaciones-contador');
        const oculto = campana.querySelector('.visually-hidden');

        if (nuevas > 0) {
            if (!contador) {
                contador = document.createElement('span');
                contador.className = 'badge rounded-pill bg-danger notificaciones-contador';
                campana.appendChild(contador);
            }
            contador.textContent = nuevas > 99 ? '99+' : String(nuevas);
        } else if (contador) {
            contador.remove();
        }

        if (oculto) oculto.textContent = nuevas > 0 ? nuevas + ' nuevas' : '';
    }

    function mostrarError(texto) {
        const div = document.createElement('div');
        div.className = 'alert alert-danger m-3 small';
        div.setAttribute('role', 'alert');
        div.textContent = texto;
        panel.replaceChildren(div);
    }

    async function cargar() {
        panel.innerHTML = '<div class="text-center p-4"><div class="spinner-border spinner-border-sm" role="status"><span class="visually-hidden">Cargando...</span></div></div>';

        try {
            const respuesta = await fetch(campana.dataset.panelUrl, { headers: cabeceras });
            if (!respuesta.ok) throw new Error();
            panel.innerHTML = await respuesta.text();
        } catch {
            mostrarError('No fue posible cargar sus notificaciones.');
        }
    }

    function abrir() {
        panel.classList.remove('d-none');
        campana.setAttribute('aria-expanded', 'true');
        campana.classList.add('activa');
        cargar();
    }

    function cerrar() {
        panel.classList.add('d-none');
        campana.setAttribute('aria-expanded', 'false');
        campana.classList.remove('activa');
    }

    campana.addEventListener('click', function (evento) {
        evento.preventDefault();
        panel.classList.contains('d-none') ? abrir() : cerrar();
    });

    panel.addEventListener('submit', async function (evento) {
        const form = evento.target.closest('form[data-notificacion-accion]');
        if (!form) return;

        evento.preventDefault();
        const boton = form.querySelector('[type=submit]');
        if (boton) boton.disabled = true;

        try {
            const respuesta = await fetch(form.action, {
                method: 'POST',
                body: new FormData(form),
                headers: cabeceras
            });
            if (!respuesta.ok) throw new Error();

            const datos = await respuesta.json();
            if (!datos.ok) throw new Error();

            actualizarContador(datos.nuevas);
            await cargar();
        } catch {
            if (boton) boton.disabled = false;
            mostrarError('No fue posible actualizar la notificación. Intente de nuevo.');
        }
    });

    document.addEventListener('click', function (evento) {
        if (panel.classList.contains('d-none')) return;
        if (panel.contains(evento.target) || campana.contains(evento.target)) return;
        cerrar();
    });

    document.addEventListener('keydown', function (evento) {
        if (evento.key === 'Escape' && !panel.classList.contains('d-none')) {
            cerrar();
            campana.focus();
        }
    });
})();
