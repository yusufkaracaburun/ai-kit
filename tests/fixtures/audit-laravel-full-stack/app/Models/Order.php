<?php
// Fixture model that trips L2, L22.

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

// L2: God-Model > 300 LOC (🟠).
// L22: Mass assignment opened up (🔴): every column is writable from request input.
class Order extends Model
{
    protected $guarded = [];
}
