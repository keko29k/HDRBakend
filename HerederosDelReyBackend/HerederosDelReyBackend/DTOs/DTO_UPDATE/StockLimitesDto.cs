using System.ComponentModel.DataAnnotations;

namespace HerederosDelReyBackend.DTOs.DTO_UPDATE
{
    /// <summary>
    /// Stock mínimo y máximo de un producto en una sucursal.
    /// Mínimo = cuándo hay que reponer; máximo = hasta cuánto reponer
    /// (sirve para calcular la cantidad sugerida a comprar).
    /// </summary>
    public class StockLimitesDto
    {
        [Range(1, int.MaxValue, ErrorMessage = "Seleccione un producto.")]
        public int IdProducto { get; set; }

        /// <summary>El controlador la fija según el token para los vendedores.</summary>
        public int IdSucursal { get; set; }

        [Range(0, 999999999, ErrorMessage = "El stock mínimo no puede ser negativo.")]
        public decimal StockMinimo { get; set; }

        /// <summary>null o 0 = sin máximo (no se calcula cantidad sugerida).</summary>
        [Range(0, 999999999, ErrorMessage = "El stock máximo no puede ser negativo.")]
        public decimal? StockMaximo { get; set; }
    }
}
