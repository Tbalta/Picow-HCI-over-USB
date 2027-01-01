with Interfaces.C;
with HAL; use HAL;
with CYW43;
with Logger;
with Unchecked_Conversion;
with Util;
with USB.Device.Bluetooth;
with RP.Device;
package body Bluetooth is
   use type Interfaces.C.int;

   HCI_Buffer_Size : constant := 2048;
   Hex_Digits      : constant String := "0123456789ABCDEF";

   RX_State              : USB_RX_State := (others => <>);
   RX_Transmission_Count : Unsigned_32 := 0;
   TX_Transmission_Count : Unsigned_32 := 0;
   TX_Transmission_Fail_Count : Unsigned_32 := 0;
   CPU2_State : CPU2_Status := Idle;

   procedure Dump_Hex
     (Data : UInt8_Array; Data_Length : Natural; USB_Write : Boolean)
   is
      Bytes_Per_Line : constant := 32;
      Char_Per_Byte  : constant := 3; -- ' 00'
      Line           : String (1 .. 2 + Bytes_Per_Line * Char_Per_Byte);
      Byte_Sent      : Natural := 0;
   begin
      Line (1 .. 2) := (if USB_Write then "< " else "> ");

      while Byte_Sent < Data_Length loop
         declare
            Count    : constant Natural :=
              Natural'Min (Bytes_Per_Line, Data_Length - Byte_Sent);
            Position : Natural := 3;
            Value    : Natural := 0;
         begin
            for Index in 0 .. Count - 1 loop
               Value :=
                 Natural
                   (Data (Data'First + Byte_Sent + Index));
               Line (Position) := Hex_Digits (Value / 16 + 1);
               Line (Position + 1) := Hex_Digits (Value mod 16 + 1);
               Position := Position + 2;
               if Index < Count - 1 then
                  Line (Position) := ' ';
                  Position := Position + 1;
               end if;
            end loop;
            Logger.Log (Line (1 .. Position - 1));
            Byte_Sent := Byte_Sent + Count;
         end;
      end loop;
   end Dump_Hex;

   HCI_Buffer : aliased Storage_Array (1 .. HCI_Buffer_Size)
   with Alignment => 4;

   task body HCI_To_USB is
      Length       : aliased Unsigned_32 := 0;
      Write_Length : HAL.UInt32 := 0;
      Result       : Interfaces.C.int;

      Sent  : HAL.UInt32 := 0;
      Total : HAL.UInt32 := 0;
   begin
      Util.USB_Status.Wait_Connected;
      Logger.Log ("Starting HCI USB task");
      loop
         if Test_CPU2_Flag then
            Logger.Log ("Hello from CPU2");
            Test_CPU2_Flag := False;
         end if;
         CPU2_State := Fetching_HCI_Dat;
         Result := CYW43.cyw43_bluetooth_hci_read (
                        HCI_Buffer'Address,
                        Unsigned_32 (HCI_Buffer'Length),
                        Length'Access);
         if Result = 0
            and then Length > 3
         then
            --  Dump_Hex (HCI_Buffer, Natural (Length - 3), True);
         CPU2_State := Writing_To_USB;
            Total := UInt32 (Length - 3);
            Sent := 0;
            while Sent < Total
             loop
               Write_Length := UInt32'Min (Total - Sent, 64);
               Util.USB_Access.Write_BT
                 (HCI_Buffer
                    (HCI_Buffer'First + 3 + Storage_Offset (Sent))'Address,
                  Write_Length);

               if Write_Length = 0 then
                  TX_Transmission_Fail_Count :=
                    TX_Transmission_Fail_Count + 1;
                  delay 0.001;
               else
                  Sent := Sent + Write_Length;
               end if;
            end loop;
            TX_Transmission_Count := TX_Transmission_Count + 1;
            Sent := 0;
         end if;
         CPU2_State := Idle;

         delay 0.001;
      end loop;
   end HCI_To_USB;

   procedure Read_Preamble is
      Packet_Type : HCI_Packet_Type
      with Address => RX_State.Data (RX_State.Data'First)'Address;
      Read_Length     : UInt32;
      Expected_Length : UInt32;

      Preamble_Buffer : aliased Storage_Array (1 .. 10)
         with Alignment => 4;

      Command_Preamble : HCI_Command_Preamble
         with Address => Preamble_Buffer'Address;
      ACL_Preamble     : HCI_ACL_Preamble
         with Address => Preamble_Buffer'Address;
      SCO_Preamble     : HCI_SCO_Preamble
         with Address => Preamble_Buffer'Address;
   begin
      null;
      -- Read_Length := 1;
      -- Util.USB_Access.Read_BT (Packet_Type'Address, Read_Length);
      -- if Read_Length = 0 then
      --    return;
      -- end if;

      -- Read_Length :=
      --   (case Packet_Type is
      --      when HCI_Command => HCI_Command_Preamble'Size,
      --      when HCI_ACL     => HCI_ACL_Preamble'Size,
      --      when HCI_SCO     => HCI_SCO_Preamble'Size) / 8;
      -- Expected_Length := Read_Length;
      -- Util.USB_Access.Read_BT (Preamble_Buffer'Address, Read_Length);

      -- if Expected_Length /= Read_Length then
      --    Logger.Log ("Missing data");
      --    loop
      --       null;
      --    end loop;
      -- end if;
      -- RX_State.Data (2 .. 1 + Storage_Count (Read_Length)) :=
      --   Preamble_Buffer (1 .. Storage_Count (Read_Length));

      -- RX_State.Received_Len := 1 + Storage_Count (Read_Length);
      -- RX_State.Expected_Len :=
      --   1
      --   + Storage_Count (Read_Length)
      --   + (case Packet_Type is
      --        when HCI_Command => Storage_Count (Command_Preamble.Length),
      --        when HCI_ACL     => Storage_Count (ACL_Preamble.Length),
      --        when HCI_SCO     => Storage_Count (SCO_Preamble.Length));
      -- RX_State.In_Progress := True;
      -- Logger.Log
      --   ("Expecting "
      --    & Packet_Type'Image
      --    & " of size:"
      --    & RX_State.Expected_Len'Image);

   end Read_Preamble;

   procedure HCI_Write (CMD : UInt8_Array; Kind : HCI_Packet_Type)
   is
      -- Todo: uptade for ACL packet
      CMD_To_Write : UInt8_Array := (0, 0, 0, HCI_Packet_Type'Enum_Rep (Kind)) & CMD;
      test : Interfaces.C.int;

   begin
      test := CYW43.cyw43_bluetooth_hci_write (CMD_To_Write'Address, Unsigned_32 (CMD_To_Write'Length));
   end HCI_Write;

   procedure USB_To_HCI is
   begin
      if not Util.USB_Access.Is_Connected then
         return;
      end if;

      if not RX_State.In_Progress then
         Read_Preamble;
         return;
      end if;

      declare
         Remaining : constant Storage_Count :=
           RX_State.Expected_Len - RX_State.Received_Len;
         --  Todo: find available here
         To_Read   : Storage_Count :=  Storage_Count'Min (Remaining, 64);
      begin
         Util.USB_Access.Read_BT
           (RX_State.Data (RX_State.Received_Len + 1)'Address,
            UInt32 (To_Read));
         RX_State.Received_Len := RX_State.Received_Len + To_Read;
      end;

      if RX_State.Received_Len = RX_State.Expected_Len then
         declare
            TX_Buffer :
              Storage_Array (RX_State.Data'First .. RX_State.Received_Len + 3);
            test      : Interfaces.C.int;
         begin
            TX_Buffer (TX_Buffer'First .. TX_Buffer'First + 3) :=
              (others => 0);
            TX_Buffer (TX_Buffer'First + 3 .. TX_Buffer'Last) :=
              RX_State.Data (RX_State.Data'First .. RX_State.Received_Len);
            -- Dump_Hex (TX_Buffer, TX_Buffer'Length, False);
            test :=
              CYW43.cyw43_bluetooth_hci_write
                (TX_Buffer'Address, Unsigned_32 (TX_Buffer'Length));
         end;
         RX_Transmission_Count := RX_Transmission_Count + 1;
         RX_State := (others => <>);
      end if;
   end USB_To_HCI;

   procedure USB_To_HCI_V2 is
      Read_Buffer : UInt8_Array (1 .. Natural'Max (USB.Device.Bluetooth.Max_Event_Size, USB.Device.Bluetooth.Max_ACL_Size));
      Buf_Size    : Natural := 0;

   begin
      Util.Bluetooth_Class.Get_Command (Read_Buffer, Buf_Size);
      if Buf_Size > 0 then
         Dump_Hex (Read_Buffer, Buf_Size, False);
         HCI_Write (Read_Buffer (1 .. Buf_Size), HCI_Command);
         return;
      end if;

      Util.Bluetooth_Class.Get_ACL (RP.Device.UDC, Read_Buffer, Buf_Size);
      if Buf_Size > 0 then
         Dump_Hex (Read_Buffer, Buf_Size, False);
         HCI_Write (Read_Buffer (1 .. Buf_Size), HCI_ACL);
      end if;
      -- res := CYW43.cyw43_bluetooth_hci_write (BT_Cmd'Address, Unsigned_32 (Cmd_Size));

      -- delay 0.5;
      -- res := CYW43.cyw43_bluetooth_hci_read (Event_Buf'Address, Unsigned_32 (Event_Buf'Length), Evt_Size'Access);
      -- Dump_Hex (Event_Buf (1 .. Natural (Evt_Size)), Natural (Evt_Size), True);
      -- if Evt_Size < 4 then
      --    CYW43.Set_GPIO (0, 1);
      -- end if;
      -- Util.Bluetooth_Class.Send_Event (RP.Device.UDC, Event_Buf (5 .. Natural (Evt_Size)));
   end USB_To_HCI_V2;


   CYW43_Buffer_Header_Size : constant := 3;
   Event_TX : Transfer_State (Natural'Max (USB.Device.Bluetooth.Max_Event_Size, USB.Device.Bluetooth.Max_ACL_Size) + CYW43_Buffer_Header_Size);
   --  Todo: Currently we assume that full preamble is available in Buffer_IN
  
   procedure Read_Preamble_V2 (State : out Transfer_State; Buffer : in UInt8_Array)
   is
      Kind : constant HCI_Packet_Type
             with Import, Address => Buffer'Address;
      Preamble : HCI_Preamble (Kind)
            with Import, Address => Buffer'Address;
   begin
      State.In_Progress := True;
      State.Transfer_Kind := Kind;
      -- Todo: if this return the size of the actual preamble, not all
      State.Transfer_Total := (Preamble'Size / 8) +
         (case Kind is
            when HCI_Command => Natural (Preamble.Command_Preamble.Length),
            when HCI_ACL     => Natural (Preamble.ACL_Preamble.Length),
            when HCI_SCO     => Natural (Preamble.SCO_Preamble.Length),
            when HCI_EVT     => Natural (Preamble.EVT_Preamble.Length));
      State.Data (1 .. Buffer'Length) := Buffer;
      State.Transfer_Done := Buffer'Length;
   end Read_Preamble_V2;

   procedure Append_Data (State : in out Transfer_State; Buffer : in UInt8_Array)
   is
      Remaining : Natural := State.Transfer_Total - State.Transfer_Done;
   begin
      if Buffer'Length > Remaining then
         raise Program_Error with "Invalid Buffer lenght received";
      end if;

      State.Data (State.Transfer_Done + 1 .. State.Transfer_Done + Buffer'Length) := Buffer;
      State.Transfer_Done := State.Transfer_Done + Buffer'Length;
   end Append_Data;

   procedure HCI_To_USB_V2
   is
      res : Interfaces.C.int;
      Read_Buffer : UInt8_Array (1 .. 2048);
      Read_Size   : aliased Unsigned_32;
   begin

      res := CYW43.cyw43_bluetooth_hci_read (Read_Buffer'Address, Unsigned_32 (Read_Buffer'Length), Read_Size'Access);
      if res /= 0
         or else Read_Size < 3
      then
         return;
      end if;

      Dump_Hex (Data => Read_Buffer, Data_Length => Natural (Read_Size), USB_Write => True);
      case HCI_Packet_Type'Enum_Val (Read_Buffer (4)) is
         when HCI_ACL => null;
            Util.Bluetooth_Class.Send_ACL (RP.Device.UDC, Read_Buffer (5 .. Natural (Read_Size)));
         when HCI_EVT =>
            Util.Bluetooth_Class.Send_Event (RP.Device.UDC, Read_Buffer (5 .. Natural (Read_Size)));
         when others =>
            Logger.Log ("Impossible packet type read:" & Event_TX.Transfer_Kind'Image);
      end case;

   end HCI_To_USB_V2;


   procedure Status is
      Packet_Type : HCI_Packet_Type
      with Address => RX_State.Data (RX_State.Data'First)'Address;
   begin
      if not Util.USB_Access.Is_Connected then
         Logger.Log ("IDLE - USB Interface disconnected");
         return;
      end if;
      if not RX_State.In_Progress then
         Logger.Log ("No RX transmission ongoing");
      else
         Logger.Log ("Ongoing RX transmission");
         Logger.Log ("   For " & Packet_Type'Image);
         Logger.Log
           ("  "
            & RX_State.Received_Len'Image
            & "B out of"
            & RX_State.Expected_Len'Image);
      end if;

      Logger.Log ("  " & TX_Transmission_Count'Image & " TX done");
      Logger.Log
        ("  " & TX_Transmission_Fail_Count'Image & " TX write failures");
      Logger.Log ("  " & RX_Transmission_Count'Image & " RX done");
      Logger.Log ("CPU2_State: " & CPU2_State'Image);

   end Status;

end Bluetooth;
