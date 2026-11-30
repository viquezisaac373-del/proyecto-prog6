(function () {
    'use strict';

    function opcion(valor, texto) {
        const o = document.createElement('option');
        o.value = valor;
        o.textContent = texto;
        return o;
    }

    function iniciarHoras(form) {
        const hora = form.querySelector('[data-hora]');
        const medico = form.querySelector('[data-medico]');
        const fecha = form.querySelector('[data-fecha]');
        if (!hora || !medico || !fecha) return;

        const paciente = form.querySelector('[data-paciente]');
        const aviso = form.querySelector('[data-aviso-horas]');
        let seleccionada = hora.dataset.seleccionada || '';
        let consulta = 0;

        function mostrarAviso(texto) {
            if (!aviso) return;
            aviso.textContent = texto || '';
            aviso.classList.toggle('d-none', !texto);
        }

        async function cargarHoras() {
            const actual = ++consulta;
            hora.replaceChildren(opcion('', 'Cargando...'));
            hora.disabled = true;
            mostrarAviso('');

            if (medico.value === '0' || !fecha.value) {
                hora.replaceChildren(opcion('', 'Seleccione médico y fecha'));
                hora.disabled = false;
                return;
            }

            const parametros = new URLSearchParams({
                medicoId: medico.value,
                fecha: fecha.value,
                pacienteId: paciente ? paciente.value : (form.dataset.pacienteId || ''),
                excluirCitaId: form.dataset.excluirCita || ''
            });

            try {
                const respuesta = await fetch(form.dataset.horasUrl + '?' + parametros, {
                    headers: { 'Accept': 'application/json' }
                });
                if (!respuesta.ok) throw new Error();
                const datos = await respuesta.json();
                if (actual !== consulta) return;

                if (datos.horas.length === 0) {
                    hora.replaceChildren(opcion('', 'Sin horas disponibles'));
                } else {
                    hora.replaceChildren(opcion('', 'Seleccione una hora'),
                        ...datos.horas.map(h => opcion(h, h)));
                    if (datos.horas.includes(seleccionada)) hora.value = seleccionada;
                }
                mostrarAviso(datos.mensaje);
            } catch {
                if (actual !== consulta) return;
                hora.replaceChildren(opcion('', 'Sin horas disponibles'));
                mostrarAviso('No fue posible consultar las horas disponibles. Intente de nuevo.');
            } finally {
                if (actual === consulta) hora.disabled = false;
            }
        }

        hora.addEventListener('change', () => seleccionada = hora.value);
        medico.addEventListener('change', cargarHoras);
        fecha.addEventListener('change', cargarHoras);
        if (paciente) paciente.addEventListener('change', cargarHoras);
        cargarHoras();
    }

    document.querySelectorAll('form[data-cita-form]').forEach(iniciarHoras);

    const modalElemento = document.getElementById('modalCita');
    if (!modalElemento || !window.bootstrap) return;

    const modal = new bootstrap.Modal(modalElemento);
    const titulo = modalElemento.querySelector('.modal-title');
    const cuerpo = modalElemento.querySelector('[data-modal-cuerpo]');

    function mensajeError(texto) {
        const div = document.createElement('div');
        div.className = 'alert alert-danger mb-0';
        div.setAttribute('role', 'alert');
        div.textContent = texto;
        cuerpo.replaceChildren(div);
    }

    function mostrar(html) {
        cuerpo.innerHTML = html;
        const marcado = cuerpo.querySelector('[data-titulo]');
        titulo.textContent = marcado ? marcado.dataset.titulo : 'Cita';

        const form = cuerpo.querySelector('form[data-cita-form]');
        if (!form) return;

        if (window.jQuery && jQuery.validator && jQuery.validator.unobtrusive) {
            jQuery.validator.unobtrusive.parse(form);
        }

        iniciarHoras(form);
        form.addEventListener('submit', enviar);
        const primero = form.querySelector('select:not([disabled]), textarea, input:not([type=hidden])');
        if (primero) primero.focus();
    }

    async function abrir(url) {
        titulo.textContent = 'Cargando...';
        cuerpo.innerHTML = '<div class="text-center py-4"><div class="spinner-border" role="status"><span class="visually-hidden">Cargando...</span></div></div>';
        modal.show();

        try {
            const respuesta = await fetch(url, { headers: { 'X-Requested-With': 'XMLHttpRequest' } });
            if (!respuesta.ok) throw new Error();
            mostrar(await respuesta.text());
        } catch {
            titulo.textContent = 'Error';
            mensajeError('No fue posible abrir el formulario. Intente de nuevo.');
        }
    }

    async function enviar(evento) {
        evento.preventDefault();
        const form = evento.target;

        if (window.jQuery && jQuery.fn.valid && !jQuery(form).valid()) return;

        const boton = form.querySelector('[type=submit]');
        boton.disabled = true;

        try {
            const respuesta = await fetch(form.action, {
                method: 'POST',
                body: new FormData(form),
                headers: { 'X-Requested-With': 'XMLHttpRequest' }
            });
            if (!respuesta.ok) throw new Error();

            const tipo = respuesta.headers.get('content-type') || '';
            if (tipo.includes('application/json')) {
                const datos = await respuesta.json();
                if (datos.ok) {
                    window.location.reload();
                    return;
                }
            }

            mostrar(await respuesta.text());
        } catch {
            boton.disabled = false;
            const alerta = form.querySelector('[data-error-envio]') || document.createElement('div');
            alerta.dataset.errorEnvio = '';
            alerta.className = 'alert alert-danger small';
            alerta.textContent = 'No fue posible guardar. Revise su conexión e intente de nuevo.';
            form.prepend(alerta);
        }
    }

    document.addEventListener('click', function (evento) {
        const abridor = evento.target.closest('[data-modal-url]');
        if (abridor) {
            evento.preventDefault();
            abrir(abridor.dataset.modalUrl);
            return;
        }

        const cerrar = evento.target.closest('[data-cerrar]');
        if (cerrar && modalElemento.contains(cerrar)) {
            evento.preventDefault();
            modal.hide();
        }
    });
})();
