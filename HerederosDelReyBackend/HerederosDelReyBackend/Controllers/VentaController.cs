using HerederosDelReyBackend.DTOs;
using HerederosDelReyBackend.DTOs.DTO_CREATE;
using HerederosDelReyBackend.Interfaces;
using HerederosDelReyBackend.Security;
using HerederosDelReyBackend.Models;
using HerederosDelReyBackend.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using System.Security.Claims;

namespace HerederosDelReyBackend.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class VentaController : ControllerBase
    {
        private readonly IVentaService _service;

        public VentaController(IVentaService service)
        {
            _service = service;
        }

        [HttpGet]
        public async Task<IActionResult> GetAll()
        => Ok(await _service.GetAllAsync());


        [HttpGet("{id:int}")]
        public async Task<IActionResult> GetById(int id)
        {
            var venta = await _service.GetByIdAsync(id);

            if (venta == null)
                return NotFound(new { mensaje = "venta no encontrada" });

            return Ok(venta);
        }

        // GET api/Venta/5/detalle — cabecera, productos (con lote) y pagos/abonos.
        [HttpGet("{id:int}/detalle")]
        public async Task<IActionResult> GetDetalle(int id)
        {
            var venta = await _service.GetVistaAsync(id);

            if (venta == null)
                return NotFound(new { mensaje = "venta no encontrada" });

            return Ok(venta);
        }

        [HttpPost]
        public async Task<IActionResult> Create(VentaCreateDto dto)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            var creado = await _service.AddAsync(dto);

            return CreatedAtAction(nameof(GetById), new { id = creado.Id }, creado);
        }

        [HttpPut("{id:int}")]
        public async Task<IActionResult> Update(int id, VentaUpdateDto dto)
        {
            if (!ModelState.IsValid)
                return BadRequest(ModelState);

            var ok = await _service.UpdateAsync(id, dto);

            if (!ok)
                return NotFound(new { mensaje = "venta no encontrada" });

            return NoContent();
        }

        [HttpDelete("{id:int}")]
        public async Task<IActionResult> Delete(int id)
        {
            var ok = await _service.DeleteAsync(id);

            if (!ok)
                return NotFound(new { mensaje = "venta no encontrada" });

            return NoContent();
        }

        [Authorize]
        [HttpGet("Paginacion")]
        public async Task<IActionResult> GetAllPag([FromQuery] PostQueryFilter filter)
        {
            // Vendedor: solo su sucursal. Administrador: la que elija (o todas).
            filter.IdSucursal = User.SucursalVisible(filter.IdSucursal);

            var response = await _service.GetAllAsync(filter);
            return Ok(response);
        }


        [HttpPost]
        [Route("venta-detalle")]
        [Authorize]
        public async Task<IActionResult> VentaDetalle([FromBody] VentaDetalleDto dto)
        {
            if (dto == null)
                return BadRequest("Datos inválidos");

            if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var idUsuario) ||
                !int.TryParse(User.FindFirst("IdSucursal")?.Value, out var idSucursal))
                return Unauthorized(new
                {
                    mensaje = "El token no contiene usuario y sucursal válidos"
                });

            try
            {
                var idVenta = await _service.VentaDetalle(dto, idUsuario, idSucursal);

                return Ok(new
                {
                    message = "Venta registrada correctamente",
                    idVenta = idVenta
                });
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new { mensaje = ex.Message });
            }
            catch (Exception ex)
            {
                return StatusCode(500, new
                {
                    message = "Error interno",
                    error = ex.Message
                });
            }
        }

        [HttpPost("{idVenta:int}/abonar-credito")]
        [Authorize]
        public async Task<IActionResult> RegistrarAbonoCredito(
    int idVenta,
    [FromBody] RegistrarAbonoCreditoDto dto)
        {
            try
            {
                // Obtener el usuario autenticado
                var idUsuarioClaim = User.FindFirstValue(ClaimTypes.NameIdentifier);
                var idSucursalClaim = User.FindFirst("IdSucursal")?.Value;

                if (!int.TryParse(idUsuarioClaim, out int idUsuario) ||
                    !int.TryParse(idSucursalClaim, out int idSucursal))
                {
                    return Unauthorized(new
                    {
                        mensaje = "No se pudo identificar al usuario o su sucursal."
                    });
                }

                // Registrar el abono
                await _service.RegistrarAbonoCreditoAsync(
                    idVenta,
                    dto,
                    idUsuario,
                    idSucursal);

                return Ok(new
                {
                    mensaje = "Abono registrado correctamente."
                });
            }
            catch (ArgumentException ex)
            {
                return BadRequest(new
                {
                    mensaje = ex.Message
                });
            }
            catch (Exception)
            {
                return StatusCode(500, new
                {
                    mensaje = "Ocurrió un error al registrar el abono."
                });
            }
        }

    }
}
